#if !PRINT_SHARE
import SwiftUI

struct LivePrinterQueue: View {
    let config: PrinterConfiguration
    @State private var jobs: [RemotePrintJob] = []
    @State private var busy = false
    @State private var message = "Refresh to query your active jobs."
    @State private var selected: RemotePrintJob?
    var body: some View {
        List {
            Section { Text(message).font(.footnote)
                Button("Refresh queue") { Task { await refresh() } }.disabled(busy)
                if busy { ProgressView() }
            }
            Section("My active jobs") {
                ForEach(jobs) { job in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(job.name)
                            Text("Job #\(job.id) · \(job.status)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if job.canCancel {
                            Button("Cancel", role: .destructive) { selected = job }.buttonStyle(.borderless).disabled(busy)
                        }
                    }
                }
            }
            Text("Some routers restrict queue access. Cancellation cannot stop pages already buffered by the printer.").font(.caption)
        }
        .navigationTitle("Print queue")
        .task { await refresh() }
        .confirmationDialog("Cancel this job?", isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } }), titleVisibility: .visible, presenting: selected) { job in
            Button("Cancel job #\(job.id)", role: .destructive) { Task { await cancel(job) } }
            Button("Keep job", role: .cancel) {}
        } message: { job in Text(job.name) }
    }
    @MainActor private func refresh() async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        do {
            let result = try await IPPClient.send(config, operation: .getJobs)
            guard result.accepted else { throw PrintError.message("Queue unavailable: IPP " + result.statusCode) }
            jobs = result.jobs
            message = jobs.isEmpty ? "No active jobs returned by this queue." : "\(jobs.count) active jobs returned."
        } catch { message = error.localizedDescription; jobs = [] }
    }
    @MainActor private func cancel(_ job: RemotePrintJob) async {
        guard !busy, job.canCancel else { return }
        busy = true
        do {
            let result = try await IPPClient.send(config, operation: .cancelJob, jobID: job.id)
            guard result.accepted else { throw PrintError.message("Cancellation rejected: IPP " + result.statusCode) }
            busy = false
            await refresh()
            message = "Cancellation accepted. " + message
        } catch { busy = false; message = error.localizedDescription }
    }
}
#endif
