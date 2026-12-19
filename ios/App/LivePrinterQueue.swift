#if !PRINT_SHARE
import SwiftUI

struct LivePrinterQueue: View {
    let config: PrinterConfiguration
    @State private var snapshot: PrinterQueueSnapshot?
    @State private var busy = false
    @State private var message = "Refresh to query your active jobs."
    @State private var selected: RemotePrintJob?
    // Invalidate in-flight responses when the view disappears or access context changes.
    @State private var generation = UUID()

    private var currentJobs: [RemotePrintJob] {
        guard let snapshot, snapshot.identity == config.queueIdentity else { return [] }
        return snapshot.jobs
    }

    var body: some View {
        List {
            Section {
                Text(message).font(.footnote)
                Button("Refresh queue") { Task { await refresh() } }.disabled(busy)
                if busy { ProgressView() }
            }
            Section("My active jobs") {
                ForEach(currentJobs) { job in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(job.name)
                            Text("Job #\(job.id) · \(job.status)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if snapshot?.permitsCancellation(of: job, config: config) == true {
                            Button("Cancel", role: .destructive) { selected = job }.buttonStyle(.borderless).disabled(busy)
                        }
                    }
                }
            }
            Text("Some routers restrict queue access. Cancellation cannot stop pages already buffered by the printer.").font(.caption)
        }
        .navigationTitle("Print queue")
        .task(id: config.queueIdentity) {
            invalidate()
            await refresh()
        }
        .onDisappear { invalidate() }
        .confirmationDialog("Cancel this job?", isPresented: Binding(get: {
            selected != nil && snapshot?.identity == config.queueIdentity
        }, set: { if !$0 { selected = nil } }), titleVisibility: .visible, presenting: selected) { job in
            Button("Cancel job #\(job.id)", role: .destructive) { Task { await cancel(job) } }
            Button("Keep job", role: .cancel) {}
        } message: { job in Text(job.name) }
    }

    @MainActor private func invalidate() {
        generation = UUID()
        snapshot = nil
        selected = nil
        busy = false
        message = "Refresh to query your active jobs."
    }

    @MainActor private func fetch() async throws -> PrinterQueueSnapshot {
        let result = try await IPPClient.send(config, operation: .getJobs)
        return try PrinterQueueSnapshot(result, config: config)
    }

    @MainActor private func refresh() async {
        guard !busy else { return }
        busy = true
        snapshot = nil
        selected = nil
        let token = generation
        defer { if token == generation { busy = false } }
        do {
            let fresh = try await fetch()
            guard token == generation, !Task.isCancelled else { return }
            snapshot = fresh
            message = fresh.jobs.isEmpty ? "No active jobs returned by this queue." : "\(fresh.jobs.count) active jobs returned."
        } catch {
            guard token == generation, !Task.isCancelled else { return }
            message = error.localizedDescription
        }
    }

    @MainActor private func cancel(_ job: RemotePrintJob) async {
        guard !busy, snapshot?.permitsCancellation(of: job, config: config) == true else { return }
        let token = generation
        busy = true
        selected = nil
        snapshot = nil
        var attempted = false
        defer { if token == generation { busy = false } }
        do {
            // Never cancel directly from a stale display or reuse a numeric ID from another queue.
            let fresh = try await fetch()
            guard token == generation, !Task.isCancelled else { return }
            guard fresh.permitsCancellation(of: job, config: config) else {
                throw PrintError.message("The job changed or is no longer active. No cancellation was sent; refresh the queue.")
            }
            attempted = true
            let result = try await IPPClient.send(config, operation: .cancelJob, jobID: job.id)
            guard token == generation, !Task.isCancelled else { return }
            guard result.accepted else {
                message = "Cancellation rejected: IPP " + result.statusCode + ". Refresh the queue."
                return
            }
            // An acknowledged cancellation does not guarantee that buffered pages stopped.
            let accepted = "Cancellation accepted by printer. Buffered pages may still print."
            message = accepted
            do {
                let updated = try await fetch()
                guard token == generation, !Task.isCancelled else { return }
                snapshot = updated
                message = accepted + (updated.jobs.isEmpty ? " No active jobs returned." : " \(updated.jobs.count) active jobs returned.")
            } catch {
                guard token == generation, !Task.isCancelled else { return }
                message = accepted + " Queue refresh unavailable: " + error.localizedDescription
            }
        } catch {
            guard token == generation, !Task.isCancelled else { return }
            message = attempted
                ? "Cancellation outcome unknown. Check the printer and refresh before trying again. " + error.localizedDescription
                : "No cancellation sent. " + error.localizedDescription
        }
    }
}
#endif
