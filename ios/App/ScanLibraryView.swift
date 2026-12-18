#if !PRINT_SHARE
import SwiftUI
import UniformTypeIdentifiers
import VisionKit
import PDFKit

struct LibraryEntry: Identifiable {
    let url: URL
    var id: URL { url }
    var name: String { url.lastPathComponent }
    var bytes: Int { (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }
}

enum LocalDocuments {
    static func folder() throws -> URL {
        let root = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let dir = root.appendingPathComponent("Scans", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    static func entries() throws -> [LibraryEntry] {
        try FileManager.default.contentsOfDirectory(at: folder(), includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey], options: [.skipsHiddenFiles])
            .filter { $0.pathExtension.lowercased() == "pdf" && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map { LibraryEntry(url: $0) }.sorted { $0.name > $1.name }
    }
    static func save(_ data: Data) throws -> URL {
        guard !data.isEmpty, data.count <= 32 * 1024 * 1024, let pdf = PDFDocument(data: data), pdf.pageCount > 0 else {
            throw PrintError.message("Invalid or oversized scan. Scan fewer pages.")
        }
        let name = "Scan-" + UUID().uuidString + ".pdf"
        let file = try folder().appendingPathComponent(name)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }
}

struct ScanLibraryView: View {
    @State private var items: [LibraryEntry] = []
    @State private var scan = false
    @State private var error = ""
    @State private var deleting: LibraryEntry?
    var body: some View {
        List {
            Section {
                Button { scan = true } label: { Label("Scan a document", systemImage: "doc.viewfinder") }
                    .disabled(!VNDocumentCameraViewController.isSupported)
                Text("Scans are stored on this device. Use the camera's edge detection and adjust the crop before saving.").font(.caption)
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            Section("Saved scans") {
                if items.isEmpty { Text("No saved scans").foregroundStyle(.secondary) }
                ForEach(items) { item in
                    VStack(alignment: .leading) {
                        Text(item.name).lineLimit(2)
                        Text(ByteCountFormatter.string(fromByteCount: Int64(item.bytes), countStyle: .file)).font(.caption)
                        HStack {
                            ShareLink(item: item.url) { Label("Export", systemImage: "square.and.arrow.up") }
                            Spacer()
                            Button("Delete", role: .destructive) { deleting = item }.buttonStyle(.borderless)
                        }.font(.subheadline)
                    }
                }
            }
        }.navigationTitle("Scan library")
        .onAppear { reload() }
        .sheet(isPresented: $scan) {
            DocumentScanner { result in
                scan = false
                guard let result else { return }
                do { _ = try LocalDocuments.save(result.get()); reload() }
                catch { self.error = error.localizedDescription }
            }
        }
        .confirmationDialog("Delete saved scan?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { entry in
            Button("Delete", role: .destructive) {
                do { try FileManager.default.removeItem(at: entry.url); reload() }
                catch { self.error = error.localizedDescription }
            }
        }
    }
    private func reload() {
        do { items = try LocalDocuments.entries(); error = "" }
        catch { self.error = error.localizedDescription }
    }
}
#endif
