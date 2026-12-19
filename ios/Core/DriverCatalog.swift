import Foundation

public enum DriverCatalog {
    // Only recommend languages explicitly advertised, or specific legacy models supported by the bundled encoder.
    public static func recommend(formats: [String], model: String) -> String? {
        let supported = Set(formats.map { $0.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() })
        // Queue model strings can use underscores or spaces. Match a complete model token, not a longer unrelated model number.
        let normalized = model.lowercased().replacingOccurrences(of: "_", with: " ")
        if normalized.range(of: #"\bbrother\b.*\bdcp[\s-]*151[028x]\b"#, options: .regularExpression) != nil { return "Brother raster" }
        if supported.contains("application/pdf") { return "Direct PDF" }
        if supported.contains("application/postscript") { return "PostScript" }
        if supported.contains("application/vnd.hp-pcl") { return "PCL 5 monochrome" }
        if supported.contains("image/pwg-raster") { return "PWG Raster" }
        if supported.contains("image/urf") { return "Apple Raster (URF)" }
        return nil
    }
}
