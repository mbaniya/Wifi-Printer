import Foundation
import XCTest
@testable import PrintCore

final class StandardRasterTests: XCTestCase {
    let bits: [UInt8] = [0,255,0xa5,255,0,0x5a]
    func testCommonSyntheticFixture() throws {
        // Identical source pixels and byte fixtures to tests/StandardRasterTest.java.
        let e="\u{1B}"
        var expected=Data("\(e)E\(e)&l26A\(e)&l0O\(e)&l1X\(e)*t300R\(e)*r24S\(e)*r2T\(e)*b0M\(e)*r1A\(e)*b3W".utf8)
        expected += Data(bits[0..<3]); expected += Data((e+"*b3W").utf8); expected += Data(bits[3..<6]); expected += Data((e+"*rB\u{0C}"+e+"E").utf8)
        let pcl=try StandardRaster.encode(bits:bits,width:24,height:2,stride:3,dpi:300,paper:.a4,language:"PCL 5 monochrome")
        XCTAssertEqual(pcl,expected)
        let ps="%!PS-Adobe-3.0\n<< /PageSize [595 842] /NumCopies 1 >> setpagedevice\n8 12 translate 5.76 0.48 scale\n24 2 1 [24 0 0 -2 0 2] { currentfile 3 string readhexstring pop } image\nff005a\n00ffa5\nshowpage\n"
        XCTAssertEqual(try StandardRaster.encode(bits:bits,width:24,height:2,stride:3,dpi:300,paper:.a4,language:"PostScript"),Data(ps.utf8))
    }
    func testRejectMalformedJobs() throws {
        for language in ["PCL 5 monochrome","PostScript"] {
            let one=try StandardRaster.encode(bits:bits,width:24,height:2,stride:3,dpi:300,paper:.a4,language:language), two=one+one
            func validate(_ data: Data, pages: Int = 2, width: Int = 24, stride: Int = 3, driver: String? = nil) throws {
                try StandardRaster.validate(data,width:width,height:2,stride:stride,dpi:300,paper:.a4,language:driver ?? language,pages:pages)
            }
            XCTAssertNoThrow(try validate(two))
            XCTAssertThrowsError(try validate(two,pages:1))
            XCTAssertThrowsError(try validate(one))
            XCTAssertThrowsError(try validate(Data(two.dropLast())))
            XCTAssertThrowsError(try validate(two+Data([0])))
            XCTAssertThrowsError(try validate(two,width:25,stride:4))
            XCTAssertThrowsError(try validate(two,driver:language == "PostScript" ? "PCL 5 monochrome" : "PostScript"))
            XCTAssertThrowsError(try validate(two,pages:101))
            XCTAssertThrowsError(try StandardRaster.encode(bits:Array(bits.dropLast()),width:24,height:2,stride:3,dpi:300,paper:.a4,language:language))
        }
    }
}
