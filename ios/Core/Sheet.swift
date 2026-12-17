import Foundation

enum Paper: Int, CaseIterable, Codable, Sendable {
    case a4, letter, a5
    var title: String { ["A4", "US Letter", "A5"][rawValue] }
    var width: Int { [595,612,420][rawValue] }
    var height: Int { [842,792,595][rawValue] }
    var pcl: Int { [26,2,25][rawValue] }
    func pixels(_ dpi: Int, full: Bool) -> (Int,Int) {
        if full {
            return ([21000,21590,14800][rawValue]*dpi/2540, [29700,27940,21000][rawValue]*dpi/2540)
        }
        return ((width-16)*dpi/72,(height-24)*dpi/72)
    }
}
struct Sheet: Sendable {
    var paper: Paper = .a4
    var percent = 100
    var rotate = false
    var enlarge = true
    func target(_ rect: CGRect, margin: CGFloat) -> CGRect {
        let area = rect.insetBy(dx:margin,dy:margin)
        let inset = CGFloat(100-min(100,max(25,percent)))/200
        return area.insetBy(dx:area.width*inset,dy:area.height*inset)
    }
}
