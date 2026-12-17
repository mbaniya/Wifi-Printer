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

    static func directPDF(_ input: Data?, pages: [Int]?, copies: Int, letter: Bool, fitContent: Bool, landscape: Bool) throws -> Data {
        let pdf = openPDF(input)
        if let pdf { guard pdf.isUnlocked, pdf.allowsPrinting, (1...20).contains(pdf.numberOfPages) else { throw PrintError.message("PDF not printable.") } }
        let selected = pages ?? Array(1...(pdf?.numberOfPages ?? 1))
        guard !selected.isEmpty, selected.allSatisfy({ (1...(pdf?.numberOfPages ?? 1)).contains($0) }), (1...10).contains(copies), selected.count * copies <= 100 else { throw PrintError.message("Select 1–100 valid sheets.") }
        let size = CGSize(width:letter ? 612 : 595,height:letter ? 792 : 842)
        let rect = CGRect(origin:.zero,size:size)
        let renderer = UIGraphicsPDFRenderer(bounds:rect)
        let result = renderer.pdfData { output in
            for n in Array(repeating:selected,count:copies).flatMap({$0}) {
                output.beginPage()
                let ctx = output.cgContext
                let target = rect.insetBy(dx:14,dy:14)
                if let page = pdf?.page(at:n) {
                    ctx.saveGState(); ctx.translateBy(x:0,y:rect.height); ctx.scaleBy(x:1,y:-1)
                    let t = page.getDrawingTransform(.cropBox,rect:target,rotate:landscape ? 90 : 0,preserveAspectRatio:true)
                    ctx.clip(to:target)
                    if fitContent,
                       let sample = CGContext(data:nil,width:595,height:842,bitsPerComponent:8,bytesPerRow:595,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) {
                        let sampleRect = CGRect(x:0,y:0,width:595,height:842)
                        let sampleTarget = sampleRect.insetBy(dx:14,dy:14)
                        sample.setFillColor(gray:1,alpha:1); sample.fill(sampleRect); sample.clip(to:sampleTarget)
                        sample.concatenate(page.getDrawingTransform(.cropBox,rect:sampleTarget,rotate:landscape ? 90 : 0,preserveAspectRatio:true))
                        sample.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); sample.drawPDFPage(page)
                        if let ink = inkBounds(sample), let zoom = PDFLayout.contentTransform(ink:ink,target:sampleTarget) {
                            ctx.concatenate(CGAffineTransform(a:zoom.scale,b:0,c:0,d:zoom.scale,tx:zoom.tx*rect.width/595,ty:zoom.ty*rect.height/842))
                        }
                    }
                    ctx.concatenate(t); ctx.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); ctx.drawPDFPage(page); ctx.restoreGState()
                } else if let input, let photo = UIImage(data:input) {
                    let s = min(target.width/photo.size.width,target.height/photo.size.height)
                    let w = photo.size.width*s, h = photo.size.height*s
                    photo.draw(in:CGRect(x:target.midX-w/2,y:target.midY-h/2,width:w,height:h))
                } else {
                    ("WiFi Printer — test page" as NSString).draw(at:CGPoint(x:30,y:30),withAttributes:[.font:UIFont.systemFont(ofSize:24)])
                }
            }
        }
        guard result.count <= 48*1024*1024 else { throw PrintError.message("Job exceeds 48 MB.") }
        return result
    }

    static func thumbnail(_ input: Data, page n: Int, letter: Bool, fitContent: Bool, landscape: Bool) -> UIImage? {
        let width = 595, height = letter ? 770 : 842
        guard let ctx = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return nil }
        let rect = CGRect(x:0,y:0,width:width,height:height), target = rect.insetBy(dx:14,dy:14)
        ctx.setFillColor(gray:1,alpha:1); ctx.fill(rect)
        if let page = openPDF(input)?.page(at:n) {
            let transform = page.getDrawingTransform(.cropBox,rect:target,rotate:landscape ? 90 : 0,preserveAspectRatio:true)
            func draw(_ zoom: CGAffineTransform) {
                ctx.saveGState(); ctx.clip(to:target); ctx.concatenate(zoom); ctx.concatenate(transform)
                ctx.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); ctx.drawPDFPage(page); ctx.restoreGState()
            }
            draw(.identity)
            if fitContent, let ink = inkBounds(ctx), let zoom = PDFLayout.contentTransform(ink:ink,target:target) {
                ctx.setFillColor(gray:1,alpha:1); ctx.fill(rect)
                draw(CGAffineTransform(a:zoom.scale,b:0,c:0,d:zoom.scale,tx:zoom.tx,ty:zoom.ty))
            }
        } else if let source = CGImageSourceCreateWithData(input as CFData,nil),
                  let img = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1200] as CFDictionary) {
            let scale = min(target.width/CGFloat(img.width),target.height/CGFloat(img.height))
            let w = CGFloat(img.width)*scale, h = CGFloat(img.height)*scale
            ctx.draw(img,in:CGRect(x:target.midX-w/2,y:target.midY-h/2,width:w,height:h))
        }
        return ctx.makeImage().map { UIImage(cgImage:$0) }
    }

    // A nil input creates a built-in alignment sheet. Never upload a document for conversion.
    static func render(_ input: Data?, dpi: Int, letter: Bool, economy: Bool, fitContent: Bool = false, pages: [Int]? = nil, copies: Int = 1, language: String = "Brother raster", landscape: Bool = false) throws -> Data {
        if language == "Direct PDF" { return try directPDF(input, pages: pages, copies: copies, letter: letter, fitContent: fitContent, landscape: landscape) }
        var alternate = Data()
        let brother = language == "Brother raster"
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
        let handle = brother ? out.path.withCString({ pc_job_create($0) }) : nil
        if brother && handle == nil { throw PrintError.message("Cannot create temporary job.") }
        var closed = false
        defer { if !closed, let handle { pc_job_cancel(handle) } }
        let width = Int(((letter ? 612.0 : 595.0) - 16) * Double(dpi) / 72)
        let height = Int(((letter ? 792.0 : 842.0) - 24) * Double(dpi) / 72)
        let stride = (width + 7) / 8
        let rect = CGRect(x:0, y:0, width:width, height:height)
        let target = rect.insetBy(dx:CGFloat(dpi)/8, dy:CGFloat(dpi)/8)
        let all = pages ?? Array(1...(pdf?.numberOfPages ?? 1))
        guard !all.isEmpty, all.allSatisfy({ (1...(pdf?.numberOfPages ?? 1)).contains($0) }), (1...10).contains(copies), all.count * copies <= 100 else { throw PrintError.message("Select 1–100 valid sheets.") }
        for pageIndex in Array(repeating: all, count: copies).flatMap({$0}) {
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
                    let pageTransform = page.getDrawingTransform(.cropBox, rect: target, rotate: landscape ? 90 : 0, preserveAspectRatio: true)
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
                    for (y, size, label) in [(36,26,"WiFi Printer  /  Test page"), (80,15,"Monochrome test   •   \(dpi) dpi"),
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
                if let handle {
                    let ok = bits.withUnsafeBufferPointer {
                        pc_job_add_page(handle,$0.baseAddress,$0.count,Int32(height),Int32(stride),Int32(dpi),
                                        letter ? 1 : 0,economy ? 1 : 0)
                    }
                    guard ok == 1 else { throw PrintError.message("Brother encoding failed.") }
                    if let size = try out.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > 48*1024*1024 {
                        throw PrintError.message("Job exceeds 48 MB. Try 300 dpi or split the PDF.")
                    }
                } else {
                    alternate += try StandardRaster.encode(bits:bits,width:width,height:height,stride:stride,dpi:dpi,letter:letter,language:language)
                    guard alternate.count <= 48*1024*1024 else { throw PrintError.message("Job exceeds 48 MB.") }
                }
            }
        }
        guard let handle else { return alternate }
        closed = true
        guard pc_job_finish(handle) == 1 else { throw PrintError.message("Failed to finish print stream.") }
        return try Data(contentsOf:out)
    }
}
