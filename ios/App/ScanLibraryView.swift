#if !PRINT_SHARE
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import VisionKit
import PDFKit
import CoreImage
import CoreImage.CIFilterBuiltins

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
        let total = try entries().reduce(Int64(0)) { $0 + Int64($1.bytes) }
        guard total + Int64(data.count) <= 128 * 1024 * 1024 else { throw PrintError.message("Scan library limit: 128 MB. Delete older scans.") }
        let name = "Scan-" + UUID().uuidString + ".pdf"
        let file = try folder().appendingPathComponent(name)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }
}

struct ScanLibraryView: View {
    @State private var items: [LibraryEntry] = []
    @State private var scan = false
    @State private var photo:PhotosPickerItem?
    @State private var crop:ScanSource?
    @State private var error = ""
    @State private var deleting: LibraryEntry?
    @State private var preview: LibraryEntry?
    @State private var filter = "Original"
    @State private var pendingScan: Data?
    @State private var saving = false
    var body: some View {
        List {
            Section {
                Button { scan = true } label: { Label("Scan a document", systemImage: "doc.viewfinder") }
                    .disabled(!VNDocumentCameraViewController.isSupported || saving || pendingScan != nil)
                PhotosPicker(selection:$photo,matching:.images) {
                    Label("Adjust photo edges",systemImage:"crop")
                }.disabled(saving || pendingScan != nil)
                Text("Scans are stored on this device. Use the camera's edge detection and adjust the crop before saving.").font(.caption)
                Picker("Enhancement", selection: $filter) { ForEach(["Original", "Grayscale", "High contrast"], id: \.self) { Text($0) } }.disabled(saving)
                if pendingScan != nil { Button("Save reviewed scan") { savePending() }.disabled(saving); Button("Discard unsaved scan", role: .destructive) { pendingScan = nil }.disabled(saving) }
                if saving { ProgressView() }
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            Section("Saved scans") {
                if items.isEmpty { Text("No saved scans").foregroundStyle(.secondary) }
                ForEach(items) { item in
                    VStack(alignment: .leading) {
                        Text(item.name).lineLimit(2)
                        Text(ByteCountFormatter.string(fromByteCount: Int64(item.bytes), countStyle: .file)).font(.caption)
                        HStack {
                            Button("Preview") { preview = item }.buttonStyle(.borderless)
                            ShareLink(item: item.url) { Label("Export", systemImage: "square.and.arrow.up") }
                            Spacer()
                            Button("Delete", role: .destructive) { deleting = item }.buttonStyle(.borderless)
                        }.font(.subheadline)
                    }
                }
            }
        }.navigationTitle("Scan library")
        .onAppear { reload() }
        .onChange(of:photo) { _, item in
            guard let item else {return}
            saving=true
            Task {
                defer { saving=false;photo=nil }
                do {
                    if let bytes=try await item.loadTransferable(type:Data.self) {
                        crop=try ScanSource.decode(bytes)
                    }
                } catch { self.error=error.localizedDescription }
            }
        }
        .fullScreenCover(item:$crop) { source in
            EdgeEditor(source:source) { data in pendingScan=data;error="" }
        }
        .sheet(isPresented: $scan) {
            DocumentScanner { result in
                scan = false
                guard let result else { return }
                do { pendingScan = try result.get(); error = "Scan captured. Choose enhancement, then save." }
                catch { self.error = error.localizedDescription }
            }
        }
        .sheet(item: $preview) { entry in
            NavigationStack {
                ScanPDFPreview(url: entry.url).navigationTitle("Scan preview").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { preview = nil } } }
            }
        }
        .confirmationDialog("Delete saved scan?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { entry in
            Button("Delete", role: .destructive) {
                do { try FileManager.default.removeItem(at: entry.url); reload() }
                catch { self.error = error.localizedDescription }
            }
        }
    }
    private func savePending() {
        guard let input = pendingScan, !saving else { return }
        let mode = filter
        saving = true
        Task { @MainActor in
            defer { saving = false }
            do {
                let data = try await Task.detached(priority: .userInitiated) { try ScanEnhancement.apply(input, mode: mode) }.value
                _ = try LocalDocuments.save(data)
                pendingScan = nil; reload()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func reload() {
        do { items = try LocalDocuments.entries(); error = "" }
        catch { self.error = error.localizedDescription }
    }
}
struct ScanPDFPreview: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView(); view.autoScales = true; view.document = PDFDocument(url: url); return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}

enum ScanEnhancement {
    static func apply(_ input: Data, mode: String) throws -> Data {
        guard mode != "Original" else { return input }
        guard let pdf = PDFDocument(data: input), (1...20).contains(pdf.pageCount) else {
            throw PrintError.message("Invalid scan.")
        }
        let context = CIContext()
        var failure = false
        let output = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { renderer in
            for index in 0..<pdf.pageCount {
                autoreleasepool {
                    guard let page = pdf.page(at: index) else { failure = true; return }
                    let box = page.bounds(for: .cropBox)
                    guard box.width > 0, box.height > 0, box.width.isFinite, box.height.isFinite else { failure = true; return }
                    let scale = min(3, 2200 / max(box.width, box.height))
                    let size = CGSize(width: max(1, box.width * scale), height: max(1, box.height * scale))
                    guard let cg = page.thumbnail(of: size, for: .cropBox).cgImage else { failure = true; return }
                    let filter = CIFilter.colorControls()
                    filter.inputImage = CIImage(cgImage: cg); filter.saturation = 0
                    filter.contrast = mode == "High contrast" ? 1.6 : 1
                    guard let filtered = filter.outputImage, let image = context.createCGImage(filtered, from: filtered.extent) else { failure = true; return }
                    let bounds = CGRect(origin: .zero, size: box.size)
                    renderer.beginPage(withBounds: bounds, pageInfo: [:])
                    UIImage(cgImage: image).draw(in: bounds)
                }
            }
        }
        guard !failure, output.count <= 32 * 1024 * 1024, PDFDocument(data: output)?.pageCount == pdf.pageCount else {
            throw PrintError.message("Enhancement failed or scan is too large. Try Original.")
        }
        return output
    }
}
#endif

