import UIKit
import ImageIO

enum Raster {
    private static func openPDF(_ input: Data?) -> CGPDFDocument? {
        guard let input, let provider = CGDataProvider(data: input as CFData) else { return nil }
        return CGPDFDocument(provider)
    }

    static func pdfPageCount(_ input: Data) throws -> Int? {
        guard let pdf = openPDF(input) else {
            if input.prefix(1024).range(of: Data("%PDF-".utf8)) != nil {
                throw PrintError.message("Could not open this PDF.")
            }
            return nil
        }
        guard pdf.isUnlocked, pdf.allowsPrinting, (1...20).contains(pdf.numberOfPages) else {
            throw PrintError.message("Use a printable, unlocked PDF of 1–20 pages.")
        }
        return pdf.numberOfPages
    }

    // Find visible ink in the top-down grayscale bitmap, then convert to Quartz coordinates.
    private static func inkBounds(_ ctx: CGContext) -> CGRect? {
        guard let pixels = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let w = ctx.width, h = ctx.height, stride = ctx.bytesPerRow
        var left = w, right = -1, top = h, bottom = -1
        for y in 0..<h {
            for x in 0..<w where pixels[y * stride + x] < 245 {
                left = min(left, x); right = max(right, x)
                top = min(top, y); bottom = max(bottom, y)
            }
        }
        guard right >= left, bottom >= top else { return nil }
        return CGRect(x: left, y: h - bottom - 1, width: right - left + 1, height: bottom - top + 1)
    }

    // A nil input creates a built-in alignment sheet. Never upload a document for conversion.
    static func render(_ input: Data?, dpi: Int, letter: Bool, economy: Bool, fitContent: Bool = false) throws -> Data {
        let pdf = openPDF(input)
        var image: CGImage?
        if let pdf {
            guard pdf.isUnlocked, pdf.allowsPrinting, (1...20).contains(pdf.numberOfPages) else {
                throw PrintError.message("Use a printable, unlocked PDF of 1–20 pages.")
            }
        } else if let input {
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                            kCGImageSourceCreateThumbnailWithTransform:true,
                                            kCGImageSourceThumbnailMaxPixelSize:dpi * 12]
            guard let source = CGImageSourceCreateWithData(input as CFData, nil),
                  let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            else { throw PrintError.message("Could not decode this file. Choose a PDF or still image.") }
            image = thumb
        }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: out) }
        guard let handle = out.path.withCString({ pc_job_create($0) }) else {
            throw PrintError.message("Cannot create temporary job.")
        }
        var closed = false
        defer { if !closed { pc_job_cancel(handle) } }
        let width = Int(((letter ? 612.0 : 595.0) - 16) * Double(dpi) / 72)
        let height = Int(((letter ? 792.0 : 842.0) - 24) * Double(dpi) / 72)
        let stride = (width + 7) / 8
        let rect = CGRect(x:0, y:0, width:width, height:height)
        let target = rect.insetBy(dx:CGFloat(dpi)/8, dy:CGFloat(dpi)/8)
        for pageIndex in 1...(pdf?.numberOfPages ?? 1) {
            try Task.checkCancellation()
            try autoreleasepool {
                guard let ctx = CGContext(data:nil, width:width, height:height, bitsPerComponent:8,
                                          bytesPerRow:width, space:CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo:CGImageAlphaInfo.none.rawValue), let memory = ctx.data else {
                    throw PrintError.message("Not enough memory. Try 300 dpi.")
                }
                ctx.setFillColor(gray:1,alpha:1)
                ctx.fill(rect)
                if let pdf {
                    guard let page = pdf.page(at:pageIndex) else { throw PrintError.message("Missing PDF page.") }
                    let pageTransform = page.getDrawingTransform(.cropBox, rect: target, rotate: 0, preserveAspectRatio: true)
                    func drawPage(_ zoom: CGAffineTransform) {
                        ctx.saveGState()
                        ctx.clip(to: target)
                        ctx.concatenate(zoom)
                        ctx.concatenate(pageTransform)
                        ctx.clip(to: page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox)))
                        ctx.drawPDFPage(page)
                        ctx.restoreGState()
                    }
                    drawPage(.identity)
                    if fitContent, let ink = inkBounds(ctx),
                       let zoom = PDFLayout.contentTransform(ink: ink, target: target) {
                        // Render the original PDF again at the enlarged scale, not a magnified bitmap.
                        ctx.setFillColor(gray: 1, alpha: 1)
                        ctx.fill(rect)
                        drawPage(CGAffineTransform(a: zoom.scale, b: 0, c: 0, d: zoom.scale, tx: zoom.tx, ty: zoom.ty))
                    }
                } else if let image {
                    let scale = min(target.width / CGFloat(image.width), target.height / CGFloat(image.height))
                    let w = CGFloat(image.width)*scale, h = CGFloat(image.height)*scale
                    ctx.draw(image,in:CGRect(x:target.midX-w/2,y:target.midY-h/2,width:w,height:h))
                } else {
                    let unit = CGFloat(dpi)/72
                    ctx.scaleBy(x:unit,y:unit)
                    let box = target.applying(CGAffineTransform(scaleX:1/unit,y:1/unit))
                    ctx.setStrokeColor(gray:0,alpha:1)
                    ctx.stroke(box,width:1)
                    for i in 0..<10 {
                        ctx.setFillColor(gray:CGFloat(i)/10,alpha:1)
                        ctx.fill(CGRect(x:box.minX+24+CGFloat(i)*43,y:box.maxY-165,width:42,height:36))
                    }
                    ctx.translateBy(x:0,y:rect.height/unit)
                    ctx.scaleBy(x:1,y:-1)
                    UIGraphicsPushContext(ctx)
                    defer { UIGraphicsPopContext() }
                    for (y, size, label) in [(36,26,"PrintConf  /  Test page"), (80,15,"Brother DCP-1510   •   \(dpi) dpi"),
                                              (214,13,"Check the border and the ten grey patches for gaps or streaks.")] {
                        (label as NSString).draw(at:CGPoint(x:34,y:CGFloat(y)),withAttributes:[
                            .font:UIFont.systemFont(ofSize:CGFloat(size)), .foregroundColor:UIColor.black])
                    }
                }
                let pixels = memory.assumingMemoryBound(to:UInt8.self)
                var bits = [UInt8](repeating:0,count:stride * height)
                let matrix = [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
                for y in 0..<height {
                    let offset = (y & 3)*4
                    for x in 0..<width where Int(pixels[y*width+x]) < 8+16*matrix[offset+(x & 3)] {
                        bits[y*stride+x/8] |= UInt8(128 >> (x & 7))
                    }
                }
                let ok = bits.withUnsafeBufferPointer {
                    pc_job_add_page(handle,$0.baseAddress,$0.count,Int32(height),Int32(stride),Int32(dpi),
                                    letter ? 1 : 0,economy ? 1 : 0)
                }
                guard ok == 1 else { throw PrintError.message("Brother encoding failed.") }
                if let size = try out.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > 48*1024*1024 {
                    throw PrintError.message("Job exceeds 48 MB. Try 300 dpi or split the PDF.")
                }
            }
        }
        closed = true
        guard pc_job_finish(handle) == 1 else { throw PrintError.message("Failed to finish print stream.") }
        return try Data(contentsOf:out)
    }
}
