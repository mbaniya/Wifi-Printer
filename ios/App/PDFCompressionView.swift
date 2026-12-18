#if !PRINT_SHARE
import SwiftUI
import PDFKit
import UIKit
import UniformTypeIdentifiers

struct PDFCompressionView: View {
    @State private var source: Data?
    @State private var name = ""
    @State private var importing = false
    @State private var rasterize = false
    @State private var dpi = 144.0
    @State private var quality = 0.65
    @State private var busy = false
    @State private var output: URL?
    @State private var outputBytes = 0
    @State private var message = ""
    var body: some View {
        Form {
            Section("Original PDF") {
                Button("Choose PDF") { importing = true }.disabled(busy)
                if let source { Text(name); Text(size(source.count)).font(.caption) }
            }
            Section("Compression") {
                Toggle("Image-only compression", isOn: $rasterize).disabled(busy)
                if rasterize {
                    Text("Creates a flattened image-only PDF. Searchable text, forms, links and accessibility structure are lost. Keep the original.").font(.footnote).foregroundStyle(.secondary)
                    LabeledContent("Resolution", value: "\(Int(dpi)) dpi")
                    Slider(value: $dpi, in: 72...180, step: 12).disabled(busy)
                    LabeledContent("JPEG quality", value: "\(Int(quality * 100))%")
                    Slider(value: $quality, in: 0.3...0.9).disabled(busy)
                } else {
                    Text("Rewrites the PDF without deliberately rasterizing pages. Savings are not guaranteed; interactive features may change.").font(.footnote)
                }
                Button("Compress PDF") { start() }.disabled(busy || source == nil)
                if busy { ProgressView() }
            }
            if let output {
                Section("Result") {
                    Text(size(outputBytes))
                    ShareLink(item: output) { Label("Export compressed PDF", systemImage: "square.and.arrow.up") }
                }
            }
            if !message.isEmpty { Text(message).font(.footnote) }
        }.navigationTitle("Compress PDF")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { selected in
            do {
                let url = try selected.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let length = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard length > 0, length <= 32 * 1024 * 1024 else { throw PrintError.message("Choose a PDF under 32 MB.") }
                let data = try Data(contentsOf: url)
                guard data.count <= 32 * 1024 * 1024, let pdf = PDFDocument(data: data), !pdf.isLocked,
                      pdf.allowsCopying, (1...20).contains(pdf.pageCount) else {
                    throw PrintError.message("Choose an unlocked, copyable PDF of 1–20 pages.")
                }
                source = data; name = url.lastPathComponent; output = nil; message = ""
            } catch { message = error.localizedDescription }
        }
    }
    private func size(_ n: Int) -> String { ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file) }
    private func start() {
        guard let source, !busy else { return }
        let lossy = rasterize, resolution = dpi, q = quality
        busy = true; output = nil; message = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let data = try await Task.detached(priority: .userInitiated) {
                    try PDFCompressionView.compress(source, raster: lossy, dpi: resolution, quality: q)
                }.value
                guard data.count < source.count else {
                    message = "No smaller result at these settings. Original retained."
                    return
                }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
                try data.write(to: url, options: [.atomic, .completeFileProtection])
                output = url; outputBytes = data.count
                message = "Saved \(size(source.count - data.count)). Original unchanged."
            } catch { message = error.localizedDescription }
        }
    }
    nonisolated private static func compress(_ data: Data, raster: Bool, dpi: Double, quality: Double) throws -> Data {
        guard let pdf = PDFDocument(data: data), !pdf.isLocked, pdf.allowsCopying, (1...20).contains(pdf.pageCount) else {
            throw PrintError.message("PDF cannot be processed.")
        }
        let result: Data
        if !raster {
            guard let rewritten = pdf.dataRepresentation() else { throw PrintError.message("PDF rewrite failed.") }
            result = rewritten
        } else {
            let assembled = PDFDocument()
            for i in 0..<pdf.pageCount {
                try autoreleasepool {
                    guard let page = pdf.page(at: i) else { throw PrintError.message("Missing page.") }
                    let box = page.bounds(for: .cropBox)
                    guard box.width.isFinite, box.height.isFinite, box.width > 0, box.height > 0, box.width <= 2000, box.height <= 2000 else {
                        throw PrintError.message("Unsupported page dimensions.")
                    }
                    let ratio = min(CGFloat(dpi / 72), 2400 / max(box.width, box.height))
                    let pixelSize = CGSize(width: max(1, floor(box.width * ratio)), height: max(1, floor(box.height * ratio)))
                    let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
                    let image = UIGraphicsImageRenderer(size: pixelSize, format: format).image { ctx in
                        UIColor.white.setFill(); ctx.fill(CGRect(origin: .zero, size: pixelSize))
                        let cg = ctx.cgContext
                        cg.translateBy(x: 0, y: pixelSize.height); cg.scaleBy(x: ratio, y: -ratio)
                        cg.translateBy(x: -box.minX, y: -box.minY)
                        page.draw(with: .cropBox, to: cg)
                    }
                    guard let jpeg = image.jpegData(compressionQuality: CGFloat(quality)), let decoded = UIImage(data: jpeg) else {
                        throw PrintError.message("Image encoding failed.")
                    }
                    let rect = CGRect(origin: .zero, size: box.size)
                    let one = UIGraphicsPDFRenderer(bounds: rect).pdfData { renderer in
                        renderer.beginPage(); decoded.draw(in: rect)
                    }
                    guard let document = PDFDocument(data: one), let newPage = document.page(at: 0)?.copy() as? PDFPage else {
                        throw PrintError.message("Page encoding failed.")
                    }
                    assembled.insert(newPage, at: i)
                }
            }
            guard let rewritten = assembled.dataRepresentation() else { throw PrintError.message("PDF export failed.") }
            result = rewritten
        }
        guard result.count <= 64 * 1024 * 1024, let checked = PDFDocument(data: result), checked.pageCount == pdf.pageCount else {
            throw PrintError.message("Output validation failed.")
        }
        return result
    }
}
#endif
