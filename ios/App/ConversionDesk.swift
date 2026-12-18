#if !PRINT_SHARE
import SwiftUI
import UniformTypeIdentifiers
import UIKit
import ImageIO
import PDFKit

struct ConversionDesk: View {
    @State private var input: Data?
    @State private var sourceName = ""
    @State private var importing = false
    @State private var quality = 0.7
    @State private var maxDimension = 1600.0
    @State private var output: URL?
    @State private var outputSize = 0
    @State private var message = ""
    var body: some View {
        Form {
            Section("Input") {
                Button("Choose image") { importing = true }
                if let input {
                    Text(sourceName)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(input.count), countStyle: .file))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Image compression") {
                LabeledContent("Quality", value: "\(Int(quality * 100))%")
                Slider(value: $quality, in: 0.2...1)
                LabeledContent("Maximum side", value: "\(Int(maxDimension)) px")
                Slider(value: $maxDimension, in: 400...3200, step: 100)
                Button("Compress to JPEG") { process(pdf: false) }.disabled(input == nil)
            }
            Section("Conversion") {
                Button("Convert image to PDF") { process(pdf: true) }.disabled(input == nil)
            }
            if let output {
                Section("Output") {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(outputSize), countStyle: .file))
                    ShareLink(item: output) { Label("Export file", systemImage: "square.and.arrow.up") }
                }
            }
            if !message.isEmpty { Text(message).font(.footnote) }
        }.navigationTitle("Image tools")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size > 0, size <= 32 * 1024 * 1024 else { throw PrintError.message("Choose an image under 32 MB.") }
                let data = try Data(contentsOf: url)
                guard data.count <= 32 * 1024 * 1024, CGImageSourceCreateWithData(data as CFData, nil) != nil else {
                    throw PrintError.message("Invalid image.")
                }
                input = data; sourceName = url.lastPathComponent; output = nil; message = ""
            } catch { message = error.localizedDescription }
        }
    }
    private func process(pdf: Bool) {
        guard let input else { return }
        do {
            guard let source = CGImageSourceCreateWithData(input as CFData, nil),
                let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: Int(maxDimension)
                ] as CFDictionary) else { throw PrintError.message("Cannot decode image.") }
            let image = UIImage(cgImage: cg)
            let data: Data
            if pdf {
                let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
                data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
                    renderer.beginPage()
                    let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
                    let w = image.size.width * scale, h = image.size.height * scale
                    image.draw(in: CGRect(x: (bounds.width-w)/2, y: (bounds.height-h)/2, width: w, height: h))
                }
                guard PDFDocument(data: data)?.pageCount == 1 else { throw PrintError.message("PDF validation failed.") }
            } else {
                guard let jpeg = image.jpegData(compressionQuality: quality) else { throw PrintError.message("JPEG encoding failed.") }
                data = jpeg
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + (pdf ? ".pdf" : ".jpg"))
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            output = url; outputSize = data.count
            message = data.count >= input.count && !pdf ? "Output is not smaller. Try lower quality or resolution." : "Ready to export. Original is unchanged."
        } catch { message = error.localizedDescription }
    }
}
#endif
