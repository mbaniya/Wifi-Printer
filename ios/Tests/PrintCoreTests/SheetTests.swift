import XCTest
@testable import PrintCore
final class SheetTests: XCTestCase {
    func testGeometry() {
        XCTAssertEqual(Paper.a4.pixels(300,full:false).0,2412)
        XCTAssertEqual(Paper.a4.pixels(300,full:false).1,3408)
        XCTAssertEqual(Paper.letter.pixels(300,full:true).0,2550)
        XCTAssertEqual(Paper.a5.pixels(300,full:true).1,2480)
        let rect = CGRect(x:0,y:0,width:420,height:595)
        let r = Sheet(paper:.a5,percent:50).target(rect,margin:10)
        XCTAssertEqual(r.width,200); XCTAssertEqual(r.midX,rect.midX); XCTAssertEqual(r.midY,rect.midY)
    }
}
