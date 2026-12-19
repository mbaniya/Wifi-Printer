#if !PRINT_SHARE
import Foundation
import UIKit
import CoreText
import Vision
import PDFKit
import ImageIO

enum SearchablePDF {
    struct Result: Sendable { let data: Data; let text: String }
    // A raster copy with an invisible OCR text layer; the original is unchanged.
    static func create(_ input: Data) throws -> Result {
        let pdf = PDFDocument(data: input)
        let count = pdf?.pageCount ?? 1
        if let pdf {
            guard !pdf.isLocked, pdf.allowsCopying, (1...10).contains(count) else {
                throw PrintError.message("Choose an unlocked, copyable PDF of 1–10 pages.")
            }
        }
        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
        var failure: Error?
        var recognized: [String] = []
        var lines = 0
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
            for index in 0..<count {
                do {
                    try autoreleasepool {
                        let image: CGImage
                        let pageSize: CGSize
                        if let pdf {
                            guard let page = pdf.page(at: index) else { throw PrintError.message("Missing page.") }
                            let box = page.bounds(for: .cropBox)
                            guard box.width.isFinite, box.height.isFinite, box.width > 0, box.height > 0,
                                  max(box.width, box.height) <= 5000 else { throw PrintError.message("Invalid page size.") }
                            let scale = min(3, 2200 / max(box.width, box.height))
                            let size = CGSize(width: max(1, floor(box.width * scale)), height: max(1, floor(box.height * scale)))
                            guard let rendered = page.thumbnail(of: size, for: .cropBox).cgImage else {
                                throw PrintError.message("Page rendering failed.")
                            }
                            image = rendered
                            let longest = max(box.width, box.height)
                            let aspect = CGFloat(image.width) / CGFloat(image.height)
                            pageSize = aspect >= 1 ? CGSize(width: longest, height: longest / aspect) : CGSize(width: longest * aspect, height: longest)
                        } else {
                            guard let source = CGImageSourceCreateWithData(input as CFData, nil),
                                let rendered = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: 2200
                                ] as CFDictionary) else { throw PrintError.message("Unsupported image.") }
                            image = rendered
                            let scale = 842 / CGFloat(max(image.width, image.height))
                            pageSize = CGSize(width: max(1, CGFloat(image.width) * scale), height: max(1, CGFloat(image.height) * scale))
                        }
                        let request = VNRecognizeTextRequest()
                        request.recognitionLevel = .accurate
                        request.usesLanguageCorrection = true
                        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
                        let rect = CGRect(origin: .zero, size: pageSize)
                        renderer.beginPage(withBounds: rect, pageInfo: [:])
                        let cg = renderer.cgContext
                        cg.saveGState()
                        cg.setFillColor(UIColor.white.cgColor); cg.fill(rect)
                        cg.translateBy(x: 0, y: rect.height); cg.scaleBy(x: 1, y: -1)
                        cg.draw(image, in: rect)
                        var pageText: [String] = []
                        for observation in request.results ?? [] {
                            guard let candidate = observation.topCandidates(1).first, !candidate.string.isEmpty else { continue }
                            let box = observation.boundingBox
                            guard box.width > 0, box.height > 0 else { continue }
                            let target = CGRect(x: box.minX * rect.width, y: box.minY * rect.height,
                                                width: box.width * rect.width, height: box.height * rect.height)
                            let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
                            let attributed = NSAttributedString(string: candidate.string, attributes: [
                                NSAttributedString.Key(kCTFontAttributeName as String): font
                            ])
                            let line = CTLineCreateWithAttributedString(attributed)
                            var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
                            let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
                            guard width > 0, ascent + descent > 0 else { continue }
                            cg.saveGState()
                            cg.translateBy(x: target.minX, y: target.minY)
                            cg.scaleBy(x: target.width / width, y: target.height / (ascent + descent))
                            cg.textMatrix = .identity
                            cg.textPosition = CGPoint(x: 0, y: descent)
                            cg.setTextDrawingMode(.invisible)
                            CTLineDraw(line, cg)
                            cg.restoreGState()
                            pageText.append(candidate.string); lines += 1
                        }
                        cg.restoreGState()
                        recognized.append(pageText.joined(separator: "\n"))
                    }
                } catch { failure = error; break }
            }
        }
        if let failure { throw failure }
        guard lines > 0 else { throw PrintError.message("No text recognized. Use a clearer scan.") }
        guard data.count <= 64 * 1024 * 1024, let check = PDFDocument(data: data), check.pageCount == count,
            let extracted = check.string, !extracted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PrintError.message("Searchable PDF validation failed. Export recognized text instead.")
        }
        return Result(data: data, text: recognized.joined(separator: "\n\n"))
    }
}
#endif
