#if !PRINT_SHARE
import SwiftUI
import Vision
import UIKit
import ImageIO
import PDFKit
import UniformTypeIdentifiers

struct OCRDesk: View {
    @State private var source: Data?
    @State private var importing = false
    @State private var busy = false
    @State private var text = ""
    @State private var searchable: URL?
    @State private var status = "Choose one image or a PDF of up to 10 pages."
    var body: some View {
        Form {
            Section("Input") {
                Button("Choose image or PDF") { importing = true }.disabled(busy)
                Button("Recognize text offline") { recognize() }.disabled(busy || source == nil)
                Button("Create searchable PDF") { createSearchable() }.disabled(busy || source == nil)
                if busy { ProgressView() }
                Text(status).font(.footnote)
            }
            if !text.isEmpty {
                Section("Recognized text") {
                    TextEditor(text: $text).frame(minHeight: 200)
                    ShareLink(item: text) { Label("Export text", systemImage: "square.and.arrow.up") }
                }
            }
            if let searchable { Section("Searchable PDF") { ShareLink(item: searchable) { Label("Export searchable PDF", systemImage: "square.and.arrow.up") } } }
            Text("Review recognized text. Searchable PDF export creates a visual copy with an OCR text layer; forms, links, vector detail and existing accessibility structure are not preserved. The original is unchanged.").font(.caption)
        }.navigationTitle("Extract text (OCR)")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .pdf]) { selection in
            do {
                let url = try selection.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size > 0, size <= 32*1024*1024 else { throw PrintError.message("Choose a file under 32 MB.") }
                let data = try Data(contentsOf: url)
                guard data.count <= 32*1024*1024, !data.isEmpty else { throw PrintError.message("Invalid file size.") }
                source = data; text = ""; searchable = nil; status = "Ready."
            } catch { status = error.localizedDescription }
        }
    }
    private func recognize() {
        guard let source, !busy else { return }
        busy = true; text = ""; status = "Recognizing…"
        Task { @MainActor in
            defer { busy = false }
            do {
                text = try await Task.detached(priority: .userInitiated) { try OCRDesk.extract(source) }.value
                status = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No text recognized." : "Recognition completed. Review the result."
            } catch { status = error.localizedDescription }
        }
    }
    private func createSearchable() {
        guard let source, !busy else { return }
        busy = true; searchable = nil; status = "Creating searchable copy…"
        Task { @MainActor in
            defer { busy = false }
            do {
                let result = try await Task.detached(priority: .userInitiated) { try SearchablePDF.create(source) }.value
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-searchable.pdf")
                try result.data.write(to: url, options: [.atomic, .completeFileProtection])
                searchable = url; text = result.text
                status = "Searchable copy created. Review the extracted text and page appearance."
            } catch { status = error.localizedDescription }
        }
    }
    nonisolated private static func extract(_ data: Data) throws -> String {
        func read(_ image: CGImage) throws -> String {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }
        if let pdf = PDFDocument(data: data) {
            guard !pdf.isLocked, pdf.allowsCopying, (1...10).contains(pdf.pageCount) else {
                throw PrintError.message("Choose an unlocked, copyable PDF of 1–10 pages.")
            }
            var pages: [String] = []
            for n in 0..<pdf.pageCount {
                let recognized = try autoreleasepool { () throws -> String in
                    guard let page = pdf.page(at: n) else { throw PrintError.message("Missing PDF page.") }
                    let box = page.bounds(for: .cropBox)
                    guard box.width.isFinite, box.height.isFinite, box.width > 0, box.height > 0 else {
                        throw PrintError.message("Invalid page dimensions.")
                    }
                    let scale = min(3, 2400 / max(box.width, box.height))
                    let size = CGSize(width: max(1, floor(box.width * scale)), height: max(1, floor(box.height * scale)))
                    guard let image = page.thumbnail(of: size, for: .cropBox).cgImage else { throw PrintError.message("Page rendering failed.") }
                    return try read(image)
                }
                pages.append("Page \(n+1)\n" + recognized)
            }
            return pages.joined(separator: "\n\n")
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 2400
              ] as CFDictionary) else { throw PrintError.message("Unsupported image.") }
        return try read(image)
    }
}
#endif
