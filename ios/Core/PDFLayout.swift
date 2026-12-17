import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public enum PDFLayout {
    // Enlarge only when significant blank space is present; preserve aspect ratio.
    public static func contentTransform(ink: CGRect, target: CGRect) -> (scale: CGFloat, tx: CGFloat, ty: CGFloat)? {
        guard ink.width >= 4, ink.height >= 4, target.width > 0, target.height > 0 else { return nil }
        let padding = max(2, min(ink.width, ink.height) * 0.04)
        let bounds = ink.insetBy(dx: -padding, dy: -padding).intersection(target)
        guard !bounds.isEmpty else { return nil }
        let scale = min(target.width / bounds.width, target.height / bounds.height, 12)
        guard scale.isFinite, scale > 1.12 else { return nil }
        return (scale, target.midX - bounds.midX * scale, target.midY - bounds.midY * scale)
    }
}
