import Foundation

public enum DriverCatalog {
    // Only recommend languages explicitly advertised, or specific legacy models supported by the bundled encoder.
    public static func recommend(formats: [String], model: String) -> String? {
        let supported = Set(formats.map { $0.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() })
        let lower = model.lowercased()
        if lower.contains("brother"), ["dcp-1510","dcp-1512","dcp-1518","dcp-151x"].contains(where:{lower.contains($0)}) { return "Brother raster" }
        if supported.contains("application/pdf") { return "Direct PDF" }
        if supported.contains("application/postscript") { return "PostScript" }
        if supported.contains("application/vnd.hp-pcl") { return "PCL 5 monochrome" }
        if supported.contains("image/pwg-raster") { return "PWG Raster" }
        if supported.contains("image/urf") { return "Apple Raster (URF)" }
        return nil
    }
}
