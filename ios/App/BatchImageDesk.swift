#if !PRINT_SHARE
import SwiftUI
import UIKit
import ImageIO
import PDFKit
import UniformTypeIdentifiers

struct BatchImageDesk: View {
    private struct Item: Identifiable, Sendable {
        let id = UUID()
        let name: String
        let data: Data
    }
    @State private var items: [Item] = []
    @State private var outputs: [URL] = []
    @State private var importing = false
    @State private var busy = false
    @State private var quality = 0.7
    @State private var dimension = 1600.0
    @State private var status = "Choose up to 10 images totaling 32 MB."
    var body: some View {
        Form {
            Section("Images") {
                Button("Choose images") { importing = true }.disabled(busy)
                ForEach(items) { item in Text(item.name).lineLimit(1) }
                    .onMove { from, to in items.move(fromOffsets: from, toOffset: to); outputs = [] }
                    .onDelete { items.remove(atOffsets: $0); outputs = [] }
            }.disabled(busy)
            Section("Output settings") {
                LabeledContent("JPEG quality", value: "\(Int(quality*100))%")
                Slider(value: $quality, in: 0.2...1)
                LabeledContent("Maximum side", value: "\(Int(dimension)) px")
                Slider(value: $dimension, in: 400...2400, step: 100)
                Button("Compress images") { process(pdf: false) }.disabled(items.isEmpty)
                Button("Combine images into PDF") { process(pdf: true) }.disabled(items.isEmpty)
            }.disabled(busy)
            if busy { ProgressView() }
            Text(status).font(.footnote)
            if !outputs.isEmpty {
                Section("Export") {
                    ShareLink(items: outputs) { Label("Share all results", systemImage: "square.and.arrow.up") }
                    ForEach(outputs, id: \.self) { url in ShareLink(item: url) { Text(url.lastPathComponent) } }
                }
            }
        }.navigationTitle("Batch image tools").toolbar { EditButton().disabled(busy) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            do {
                let urls = try result.get()
                guard (1...10).contains(urls.count) else { throw PrintError.message("Choose 1–10 images.") }
                var loaded: [Item] = []; var total = 0
                for url in urls {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let count = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                    guard count > 0, count <= 32*1024*1024-total else { throw PrintError.message("Combined input limit: 32 MB.") }
                    let bytes = try Data(contentsOf: url)
                    guard !bytes.isEmpty, bytes.count <= 32*1024*1024-total, CGImageSourceCreateWithData(bytes as CFData, nil) != nil else {
                        throw PrintError.message("Invalid or oversized image.")
                    }
                    total += bytes.count; loaded.append(Item(name: url.lastPathComponent, data: bytes))
                }
                items = loaded; outputs = []; status = "\(items.count) images · " + size(total) + ". Reorder using Edit."
            } catch { status = error.localizedDescription }
        }
    }
    private func size(_ n: Int) -> String { ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file) }
    private func process(pdf: Bool) {
        guard !items.isEmpty, !busy else { return }
        let selected = items, q = quality, maxSide = Int(dimension)
        busy = true; outputs = []; status = "Processing locally…"
        Task { @MainActor in
            defer { busy = false }
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try Self.build(selected, pdf: pdf, quality: q, maxSide: maxSide)
                }.value
                outputs = result.urls
                status = "\(selected.count) images · input " + size(selected.reduce(0) { $0 + $1.data.count }) + " · output " + size(result.bytes) + (result.notSmaller > 0 && !pdf ? " · \(result.notSmaller) JPEG(s) not smaller." : "") + " Originals unchanged."
            } catch { status = error.localizedDescription }
        }
    }
    nonisolated private static func build(_ items: [Item], pdf: Bool, quality: Double, maxSide: Int) throws -> (urls: [URL], bytes: Int, notSmaller: Int) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("batch-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var urls: [URL] = []; var total = 0; var notSmaller = 0
        let assembled = PDFDocument()
        do {
            for (index, item) in items.enumerated() {
                try autoreleasepool {
                    guard let src = CGImageSourceCreateWithData(item.data as CFData, nil),
                        let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: maxSide
                        ] as CFDictionary) else { throw PrintError.message("Cannot decode image \(index+1).") }
                    let image = UIImage(cgImage: cg)
                    let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
                    let rect = CGRect(origin: .zero, size: image.size)
                    let opaque = UIGraphicsImageRenderer(size: image.size, format: format).image { renderer in
                        UIColor.white.setFill(); renderer.fill(rect); image.draw(in: rect)
                    }
                    guard let jpeg = opaque.jpegData(compressionQuality: CGFloat(quality)), jpeg.count <= 48*1024*1024-total else {
                        throw PrintError.message("Batch exceeds 48 MB.")
                    }
                    total += jpeg.count
                    if jpeg.count >= item.data.count { notSmaller += 1 }
                    if pdf {
                        guard let decoded = UIImage(data: jpeg) else { throw PrintError.message("JPEG decode failed.") }
                        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
                        let one = UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
                            renderer.beginPage()
                            let scale = min(bounds.width/decoded.size.width, bounds.height/decoded.size.height)
                            let w = decoded.size.width*scale, h = decoded.size.height*scale
                            decoded.draw(in: CGRect(x: (bounds.width-w)/2, y: (bounds.height-h)/2, width: w, height: h))
                        }
                        guard let page = PDFDocument(data: one)?.page(at: 0)?.copy() as? PDFPage else { throw PrintError.message("Page creation failed.") }
                        assembled.insert(page, at: index)
                    } else {
                        let url = folder.appendingPathComponent(String(format: "Image-%02d.jpg", index+1))
                        try jpeg.write(to: url, options: [.atomic, .completeFileProtection]); urls.append(url)
                    }
                }
            }
            if pdf {
                guard let data = assembled.dataRepresentation(), data.count <= 48*1024*1024,
                    PDFDocument(data: data)?.pageCount == items.count else { throw PrintError.message("PDF validation failed or output too large.") }
                let url = folder.appendingPathComponent("Batch.pdf")
                try data.write(to: url, options: [.atomic, .completeFileProtection]); urls = [url]; total = data.count
            }
            return (urls, total, notSmaller)
        } catch { try? FileManager.default.removeItem(at: folder); throw error }
    }
}
#endif
