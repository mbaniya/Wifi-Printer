import Foundation

enum StandardRaster {
    static func encode(bits: [UInt8], width: Int, height: Int, stride: Int, dpi: Int, letter: Bool, language: String) throws -> Data {
        if language == "PCL 5 monochrome" {
            var out = Data("\u{1B}E\u{1B}&l\(letter ? 2 : 26)A\u{1B}&l0O\u{1B}*t\(dpi)R\u{1B}*r\(width)S\u{1B}*r\(height)T\u{1B}*b0M\u{1B}*r1A".utf8)
            for row in 0..<height {
                out += Data("\u{1B}*b\(stride)W".utf8); out += Data(bits[row*stride..<(row+1)*stride])
            }
            out += Data("\u{1B}*rB\u{0C}\u{1B}E".utf8); return out
        }
        if language == "PostScript" {
            // Each page is an independent DSC document; invert bits for PostScript grayscale.
            let w = Double(width)*72/Double(dpi), h = Double(height)*72/Double(dpi)
            var out = Data("%!PS-Adobe-3.0\n<< /PageSize [\(letter ? 612 : 595) \(letter ? 792 : 842)] >> setpagedevice\n8 12 translate \(w) \(h) scale\n\(width) \(height) 1 [\(width) 0 0 -\(height) 0 \(height)] { currentfile \(stride) string readhexstring pop } image\n".utf8)
            let hex = Array("0123456789abcdef".utf8)
            for row in 0..<height {
                var line = Data(); for v in bits[row*stride..<(row+1)*stride] { let b = ~v; line.append(hex[Int(b>>4)]); line.append(hex[Int(b&15)]) }
                out += line; out.append(10)
            }
            out += Data("showpage\n".utf8); return out
        }
        throw PrintError.message("Unsupported raster language.")
    }
}
