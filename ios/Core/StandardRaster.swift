import Foundation

enum StandardRaster {
    private static func dimensions(_ width: Int, _ height: Int, _ stride: Int, _ dpi: Int) throws {
        guard (1...10000).contains(width), (1...10000).contains(height), stride == (width+7)/8,
              dpi == 300 || dpi == 600 else { throw PrintError.message("Invalid raster dimensions.") }
    }
    private static func header(width: Int, height: Int, stride: Int, dpi: Int, paper: Paper, language: String) throws -> Data {
        if language == "PCL 5 monochrome" {
            return Data("\u{1B}E\u{1B}&l\(paper.pcl)A\u{1B}&l0O\u{1B}&l1X\u{1B}*t\(dpi)R\u{1B}*r\(width)S\u{1B}*r\(height)T\u{1B}*b0M\u{1B}*r1A".utf8)
        }
        if language == "PostScript" {
            let w = Double(width)*72/Double(dpi), h = Double(height)*72/Double(dpi)
            return Data("%!PS-Adobe-3.0\n<< /PageSize [\(paper.width) \(paper.height)] /NumCopies 1 >> setpagedevice\n8 12 translate \(w) \(h) scale\n\(width) \(height) 1 [\(width) 0 0 -\(height) 0 \(height)] { currentfile \(stride) string readhexstring pop } image\n".utf8)
        }
        throw PrintError.message("Unsupported raster language.")
    }
    static func encode(bits: [UInt8], width: Int, height: Int, stride: Int, dpi: Int, paper: Paper, language: String) throws -> Data {
        try dimensions(width,height,stride,dpi)
        guard bits.count == stride*height else { throw PrintError.message("Raster length does not match dimensions.") }
        var out = try header(width:width,height:height,stride:stride,dpi:dpi,paper:paper,language:language)
        if language == "PCL 5 monochrome" {
            for row in 0..<height {
                out += Data("\u{1B}*b\(stride)W".utf8); out += Data(bits[row*stride..<(row+1)*stride])
            }
            out += Data("\u{1B}*rB\u{0C}\u{1B}E".utf8)
        } else {
            // Each page is an independent document; invert bits for PostScript grayscale.
            let hex = Array("0123456789abcdef".utf8)
            for row in 0..<height {
                var line = Data(); for v in bits[row*stride..<(row+1)*stride] { let b = ~v; line.append(hex[Int(b>>4)]); line.append(hex[Int(b&15)]) }
                out += line; out.append(10)
            }
            out += Data("showpage\n".utf8)
        }
        return out
    }
    // Validate the exact generated page grammar, not arbitrary printer programs.
    static func validate(_ data: Data, width: Int, height: Int, stride: Int, dpi: Int, paper: Paper,
                         language: String, pages: Int) throws {
        try dimensions(width,height,stride,dpi)
        guard (1...100).contains(pages), !data.isEmpty, data.count <= 48*1024*1024 else { throw PrintError.message("Invalid raster job size.") }
        let start = try header(width:width,height:height,stride:stride,dpi:dpi,paper:paper,language:language)
        let row = Data("\u{1B}*b\(stride)W".utf8), pcl = language == "PCL 5 monochrome"
        let stop = Data((pcl ? "\u{1B}*rB\u{0C}\u{1B}E" : "showpage\n").utf8)
        try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var offset = 0
            func expect(_ pattern: Data) throws {
                guard pattern.count <= bytes.count-offset else { throw PrintError.message("Truncated raster job.") }
                for b in pattern {
                    guard bytes[offset] == b else { throw PrintError.message("Invalid printer-ready payload.") }; offset += 1
                }
            }
            for _ in 0..<pages {
                try expect(start)
                for _ in 0..<height {
                    if pcl {
                        try expect(row)
                        guard stride <= bytes.count-offset else { throw PrintError.message("Truncated raster row.") }
                        offset += stride
                    } else {
                        guard stride*2+1 <= bytes.count-offset else { throw PrintError.message("Truncated PostScript row.") }
                        for _ in 0..<stride*2 {
                            let b=bytes[offset]
                            guard (48...57).contains(b) || (97...102).contains(b) else { throw PrintError.message("Invalid PostScript raster row.") }
                            offset += 1
                        }
                        guard bytes[offset] == 10 else { throw PrintError.message("Invalid PostScript row terminator.") }; offset += 1
                    }
                }
                try expect(stop)
            }
            guard offset == bytes.count else { throw PrintError.message("Unexpected trailing raster data or extra pages.") }
        }
    }
}
