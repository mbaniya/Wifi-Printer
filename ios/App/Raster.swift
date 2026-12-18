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

    private static func drawPhoto(_ image: CGImage, context: CGContext, in rect: CGRect, rotate: Bool) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x:rect.midX,y:rect.midY)
        if rotate { context.rotate(by: -.pi/2) }
        let scale = min((rotate ? rect.height : rect.width)/CGFloat(image.width),
                        (rotate ? rect.width : rect.height)/CGFloat(image.height))
        let w = CGFloat(image.width)*scale, h = CGFloat(image.height)*scale
        context.draw(image,in:CGRect(x:-w/2,y:-h/2,width:w,height:h))
    }

    static func directPDF(_ input: Data?, pages: [Int]?, copies: Int, sheet: Sheet) throws -> Data {
        let pdf = openPDF(input)
        if let pdf { guard pdf.isUnlocked, pdf.allowsPrinting, (1...20).contains(pdf.numberOfPages) else { throw PrintError.message("PDF not printable.") } }
        let selected = pages ?? Array(1...(pdf?.numberOfPages ?? 1))
        guard input != nil || (selected == [1] && copies == 1) else { throw PrintError.message("Test page must be exactly one copy.") }
        guard !selected.isEmpty, selected.allSatisfy({ (1...(pdf?.numberOfPages ?? 1)).contains($0) }), (1...10).contains(copies), selected.count * copies <= 100 else { throw PrintError.message("Select 1–100 valid sheets.") }
        var sourcePages: [Int: CGPDFPage] = [:]
        if let pdf {
            for n in selected {
                guard let page = pdf.page(at:n) else { throw PrintError.message("Missing PDF page.") }
                sourcePages[n] = page
            }
        }
        var photo: CGImage?
        if let input, pdf == nil {
            guard let source = CGImageSourceCreateWithData(input as CFData,nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:3600] as CFDictionary) else { throw PrintError.message("Unsupported image.") }
            photo = image
        }
        let size = CGSize(width:sheet.paper.width,height:sheet.paper.height)
        let rect = CGRect(origin:.zero,size:size)
        let renderer = UIGraphicsPDFRenderer(bounds:rect)
        let result = renderer.pdfData { output in
            for n in Array(repeating:selected,count:copies).flatMap({$0}) {
                output.beginPage()
                let ctx = output.cgContext
                let target = sheet.target(rect,margin:14)
                if let page = sourcePages[n] {
                    ctx.saveGState(); ctx.translateBy(x:0,y:rect.height); ctx.scaleBy(x:1,y:-1)
                    let t = page.getDrawingTransform(.cropBox,rect:target,rotate:sheet.rotate ? 90 : 0,preserveAspectRatio:true)
                    ctx.clip(to:target)
                    if sheet.enlarge,
                       let sample = CGContext(data:nil,width:sheet.paper.width,height:sheet.paper.height,bitsPerComponent:8,bytesPerRow:sheet.paper.width,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) {
                        let sampleRect = rect
                        let sampleTarget = target
                        sample.setFillColor(gray:1,alpha:1); sample.fill(sampleRect); sample.clip(to:sampleTarget)
                        sample.concatenate(page.getDrawingTransform(.cropBox,rect:sampleTarget,rotate:sheet.rotate ? 90 : 0,preserveAspectRatio:true))
                        sample.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); sample.drawPDFPage(page)
                        if let ink = inkBounds(sample), let zoom = PDFLayout.contentTransform(ink:ink,target:sampleTarget) {
                            ctx.concatenate(CGAffineTransform(a:zoom.scale,b:0,c:0,d:zoom.scale,tx:zoom.tx,ty:zoom.ty))
                        }
                    }
                    ctx.concatenate(t); ctx.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); ctx.drawPDFPage(page); ctx.restoreGState()
                } else if let photo {
                    ctx.saveGState(); ctx.translateBy(x:0,y:rect.height); ctx.scaleBy(x:1,y:-1)
                    drawPhoto(photo,context:ctx,in:target,rotate:sheet.rotate)
                    ctx.restoreGState()
                } else {
                    ("WiFi Printer — test page" as NSString).draw(at:CGPoint(x:30,y:30),withAttributes:[.font:UIFont.systemFont(ofSize:24)])
                }
            }
        }
        guard result.count <= 48*1024*1024 else { throw PrintError.message("Job exceeds 48 MB.") }
        // Reopen final printer-ready PDF; a renderer interruption must not create a partial job.
        guard result.starts(with:Data("%PDF-".utf8)), let verified = openPDF(result),
              verified.numberOfPages == selected.count*copies else { throw PrintError.message("Invalid output PDF page count.") }
        for n in 1...verified.numberOfPages {
            guard let page = verified.page(at:n) else { throw PrintError.message("Missing output PDF page.") }
            let bounds = page.getBoxRect(.mediaBox)
            guard abs(bounds.width - CGFloat(sheet.paper.width)) < 1, abs(bounds.height - CGFloat(sheet.paper.height)) < 1 else {
                throw PrintError.message("Unexpected output PDF dimensions.")
            }
            if input == nil {
                let w=sheet.paper.width, h=sheet.paper.height, r=CGRect(x:0,y:0,width:w,height:h)
                guard let sample=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else {
                    throw PrintError.message("Could not verify test page.")
                }
                sample.setFillColor(gray:1,alpha:1); sample.fill(r)
                sample.concatenate(page.getDrawingTransform(.mediaBox,rect:r,rotate:0,preserveAspectRatio:true)); sample.drawPDFPage(page)
                guard inkBounds(sample) != nil else { throw PrintError.message("Test page contains no visible ink.") }
            }
        }
        return result
    }

    static func thumbnail(_ input: Data, page n: Int, sheet: Sheet) -> UIImage? {
        let width = sheet.paper.width, height = sheet.paper.height
        guard let ctx = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return nil }
        let rect = CGRect(x:0,y:0,width:width,height:height), target = sheet.target(rect,margin:14)
        ctx.setFillColor(gray:1,alpha:1); ctx.fill(rect)
        if let page = openPDF(input)?.page(at:n) {
            let transform = page.getDrawingTransform(.cropBox,rect:target,rotate:sheet.rotate ? 90 : 0,preserveAspectRatio:true)
            func draw(_ zoom: CGAffineTransform) {
                ctx.saveGState(); ctx.clip(to:target); ctx.concatenate(zoom); ctx.concatenate(transform)
                ctx.clip(to:page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))); ctx.drawPDFPage(page); ctx.restoreGState()
            }
            draw(.identity)
            if sheet.enlarge, let ink = inkBounds(ctx), let zoom = PDFLayout.contentTransform(ink:ink,target:target) {
                ctx.setFillColor(gray:1,alpha:1); ctx.fill(rect)
                draw(CGAffineTransform(a:zoom.scale,b:0,c:0,d:zoom.scale,tx:zoom.tx,ty:zoom.ty))
            }
        } else if let source = CGImageSourceCreateWithData(input as CFData,nil),
                  let img = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1200] as CFDictionary) {
            drawPhoto(img,context:ctx,in:target,rotate:sheet.rotate)
        }
        return ctx.makeImage().map { UIImage(cgImage:$0) }
    }

    // A nil input creates a built-in alignment sheet. Never upload a document for conversion.
    static func render(_ input: Data?, dpi: Int, sheet: Sheet, economy: Bool, pages: [Int]? = nil, copies: Int = 1, language: String = "Brother raster") throws -> Data {
        if language == "Direct PDF" { return try directPDF(input, pages: pages, copies: copies, sheet: sheet) }
        guard dpi == 300 || dpi == 600 else { throw PrintError.message("Unsupported raster resolution.") }
        guard ["Brother raster", "PWG Raster", "Apple Raster (URF)", "PCL 5 monochrome", "PostScript"].contains(language) else { throw PrintError.message("Select a compatible printer language.") }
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
        let gray = language == "PWG Raster" || language == "Apple Raster (URF)"
        let handle = (brother || gray) ? out.path.withCString({ pc_job_create($0) }) : nil
        if (brother || gray) && handle == nil { throw PrintError.message("Cannot create temporary job.") }
        var closed = false
        defer { if !closed, let handle { pc_job_cancel(handle) } }
        let (width,height) = sheet.paper.pixels(dpi, full:gray)
        let stride = (width + 7) / 8
        let rect = CGRect(x:0, y:0, width:width, height:height)
        let target = sheet.target(rect,margin:CGFloat(dpi)/(gray ? 5 : 8))
        let all = pages ?? Array(1...(pdf?.numberOfPages ?? 1))
        guard input != nil || (all == [1] && copies == 1) else { throw PrintError.message("Test page must be exactly one copy.") }
        guard !all.isEmpty, all.allSatisfy({ (1...(pdf?.numberOfPages ?? 1)).contains($0) }), (1...10).contains(copies), all.count * copies <= 100 else { throw PrintError.message("Select 1–100 valid sheets.") }
        for pageIndex in Array(repeating: all, count: copies).flatMap({$0}) {
            try Task.checkCancellation()
            try autoreleasepool {
                guard let ctx = CGContext(data:nil, width:width, height:height, bitsPerComponent:8,
                                          bytesPerRow:width, space:CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo:CGImageAlphaInfo.none.rawValue), ctx.bytesPerRow == width, let memory = ctx.data else {
                    throw PrintError.message("Not enough memory. Try 300 dpi.")
                }
                ctx.setFillColor(gray:1,alpha:1)
                ctx.fill(rect)
                if let pdf {
                    guard let page = pdf.page(at:pageIndex) else { throw PrintError.message("Missing PDF page.") }
                    let pageTransform = page.getDrawingTransform(.cropBox, rect: target, rotate: sheet.rotate ? 90 : 0, preserveAspectRatio: true)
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
                    if sheet.enlarge, let ink = inkBounds(ctx),
                       let zoom = PDFLayout.contentTransform(ink: ink, target: target) {
                        // Render the original PDF again at the enlarged scale, not a magnified bitmap.
                        ctx.setFillColor(gray: 1, alpha: 1)
                        ctx.fill(rect)
                        drawPage(CGAffineTransform(a: zoom.scale, b: 0, c: 0, d: zoom.scale, tx: zoom.tx, ty: zoom.ty))
                    }
                } else if let image {
                    drawPhoto(image,context:ctx,in:target,rotate:sheet.rotate)
                } else {
                    let unit = CGFloat(dpi)/72
                    ctx.scaleBy(x:unit,y:unit)
                    let box = target.applying(CGAffineTransform(scaleX:1/unit,y:1/unit))
                    ctx.setStrokeColor(gray:0,alpha:1)
                    ctx.stroke(box,width:1)
                    for i in 0..<10 {
                        ctx.setFillColor(gray:CGFloat(i)/10,alpha:1)
                        ctx.fill(CGRect(x:box.minX+24+CGFloat(i)*(box.width-48)/10,y:box.maxY-165,width:(box.width-48)/10-1,height:36))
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
                if input == nil && inkBounds(ctx) == nil { throw PrintError.message("Test page contains no visible ink.") }
                let pixels = memory.assumingMemoryBound(to:UInt8.self)
                if gray, let handle {
                    guard pc_job_gray(handle,pixels,width*height,Int32(width),Int32(height),Int32(dpi),Int32(sheet.paper.rawValue),language == "PWG Raster" ? 0 : 1,Int32(all.count*copies)) == 1 else { throw PrintError.message("Raster encoding failed.") }
                    if let size = try out.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > 48*1024*1024 { throw PrintError.message("Job exceeds 48 MB. Split the document.") }
                    return
                }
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
                                        Int32(sheet.paper.rawValue),economy ? 1 : 0)
                    }
                    guard ok == 1 else { throw PrintError.message("Brother encoding failed.") }
                    if let size = try out.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > 48*1024*1024 {
                        throw PrintError.message("Job exceeds 48 MB. Try 300 dpi or split the PDF.")
                    }
                } else {
                    alternate += try StandardRaster.encode(bits:bits,width:width,height:height,stride:stride,dpi:dpi,paper:sheet.paper,language:language)
                    guard alternate.count <= 48*1024*1024 else { throw PrintError.message("Job exceeds 48 MB.") }
                }
            }
        }
        guard let handle else {
            try StandardRaster.validate(alternate,width:width,height:height,stride:stride,dpi:dpi,paper:sheet.paper,language:language,pages:all.count*copies)
            return alternate
        }
        closed = true
        guard pc_job_finish(handle) == 1 else { throw PrintError.message("Print stream did not pass completion and payload validation.") }
        let result = try Data(contentsOf:out)
        guard !result.isEmpty, result.count <= 48*1024*1024 else { throw PrintError.message("Invalid raster job size.") }
        return result
    }
}
