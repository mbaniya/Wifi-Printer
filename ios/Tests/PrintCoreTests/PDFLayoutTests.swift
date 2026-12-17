import Foundation
import XCTest
@testable import PrintCore

final class PDFLayoutTests: XCTestCase {
    func testTinyCenteredContentIsEnlarged() throws {
        let target = CGRect(x: 0, y: 0, width: 2400, height: 3300)
        let ink = CGRect(x: 960, y: 1500, width: 480, height: 300)
        let t = try XCTUnwrap(PDFLayout.contentTransform(ink: ink, target: target))
        XCTAssertGreaterThan(t.scale, 4)
        XCTAssertLessThanOrEqual(ink.width * t.scale, target.width)
        XCTAssertEqual(ink.midX * t.scale + t.tx, target.midX, accuracy: 0.01)
        XCTAssertEqual(ink.midY * t.scale + t.ty, target.midY, accuracy: 0.01)
    }
    func testFullPageAndBlankStayUnchanged() {
        let target = CGRect(x: 20, y: 20, width: 2400, height: 3300)
        XCTAssertNil(PDFLayout.contentTransform(ink: target, target: target))
        XCTAssertNil(PDFLayout.contentTransform(ink: .zero, target: target))
    }
    func testOffCenterContentCentersWithoutStretching() throws {
        let target = CGRect(x: 20, y: 20, width: 2400, height: 3300)
        let ink = CGRect(x: 200, y: 500, width: 700, height: 1000)
        let t = try XCTUnwrap(PDFLayout.contentTransform(ink: ink, target: target))
        XCTAssertLessThanOrEqual(ink.height * t.scale, target.height)
        XCTAssertEqual(ink.midX * t.scale + t.tx, target.midX, accuracy: 0.01)
        XCTAssertEqual(ink.midY * t.scale + t.ty, target.midY, accuracy: 0.01)
    }
}
