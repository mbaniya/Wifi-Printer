#if !PRINT_SHARE
import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct PDFPageItem: Identifiable {
    let id = UUID()
    let source: PDFDocument
    let number: Int
    let title: String
}

struct PDFDesk: View {
    @State private var pages: [PDFPageItem] = []
    @State private var importing = false
    @State private var result: URL?
    @State private var message = ""
    @State private var inputBytes = 0
    var body: some View {
        List {
            Section {
                Button { importing = true } label: { Label("Add PDF", systemImage: "plus.circle") }
                Text("Add several PDFs to merge. Remove pages to extract a range, or use Edit to reorder. Source files remain unchanged.").font(.footnote)
                if !pages.isEmpty {
                    Button("Reverse page order") { pages.reverse(); result = nil }
                    Button("Clear selection", role: .destructive) { pages = []; inputBytes = 0; result = nil }
                }
            }
            Section("Pages (\(pages.count))") {
                ForEach(pages) { item in
                    HStack {
                        Image(systemName: "doc").foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text(item.title).lineLimit(1)
                            Text("Page \(item.number + 1)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.onMove { from, to in pages.move(fromOffsets: from, toOffset: to); result = nil }
                 .onDelete { indices in pages.remove(atOffsets: indices); result = nil; if pages.isEmpty { inputBytes = 0 } }
            }
            Section {
                Button("Create new PDF") { export() }.disabled(pages.isEmpty)
                if let result { ShareLink(item: result) { Label("Export PDF", systemImage: "square.and.arrow.up") } }
                if !message.isEmpty { Text(message).font(.footnote) }
            }
        }.navigationTitle("PDF tools").toolbar { EditButton() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { selection in
            do {
                let url = try selection.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size > 0, size <= 32 * 1024 * 1024 - inputBytes else { throw PrintError.message("Combined input limit: 32 MB.") }
                let data = try Data(contentsOf: url)
                guard data.count <= 32 * 1024 * 1024 - inputBytes,
                      let pdf = PDFDocument(data: data), !pdf.isLocked, pdf.allowsCopying,
                      pdf.pageCount > 0, pdf.pageCount <= 100 - pages.count else {
                    throw PrintError.message("Choose unlocked, copyable PDFs totaling at most 100 pages.")
                }
                let newPages = (0..<pdf.pageCount).map { PDFPageItem(source: pdf, number: $0, title: url.lastPathComponent) }
                pages.append(contentsOf: newPages); inputBytes += data.count; result = nil; message = ""
            } catch { message = error.localizedDescription }
        }
    }
    private func export() {
        do {
            let pdf = PDFDocument()
            for (index, item) in pages.enumerated() {
                guard let page = item.source.page(at: item.number)?.copy() as? PDFPage else {
                    throw PrintError.message("Could not copy page \(index + 1).")
                }
                pdf.insert(page, at: index)
            }
            guard let data = pdf.dataRepresentation(), PDFDocument(data: data)?.pageCount == pages.count,
                data.count <= 64 * 1024 * 1024 else { throw PrintError.message("PDF validation failed or output exceeds 64 MB.") }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            result = url; message = "\(pages.count) pages · " + ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
        } catch { message = error.localizedDescription }
    }
}
#endif
