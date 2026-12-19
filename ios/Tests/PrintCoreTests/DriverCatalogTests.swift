import XCTest
@testable import PrintCore
final class DriverCatalogTests: XCTestCase {
    func testFormatRecommendations() {
        XCTAssertEqual(DriverCatalog.recommend(formats:["application/pdf"],model:"Unknown"),"Direct PDF")
        XCTAssertEqual(DriverCatalog.recommend(formats:["application/postscript"],model:"Unknown"),"PostScript")
        XCTAssertNil(DriverCatalog.recommend(formats:["application/octet-stream"],model:"Generic raw queue"))
        XCTAssertEqual(DriverCatalog.recommend(formats:["image/pwg-raster"],model:"Unknown"),"PWG Raster")
        XCTAssertEqual(DriverCatalog.recommend(formats:["image/urf"],model:"Unknown"),"Apple Raster (URF)")
    }
    func testLegacyModel() {
        XCTAssertEqual(DriverCatalog.recommend(formats:["application/pdf","application/octet-stream"],model:"Brother DCP-1510 series"),"Brother raster")
        XCTAssertEqual(DriverCatalog.recommend(formats:[],model:"Brother DCP-1510"),"Brother raster")
        XCTAssertNil(DriverCatalog.recommend(formats:[],model:"Brother inkjet"))
        XCTAssertEqual(DriverCatalog.recommend(formats:[],model:"BROTHER_DCP-1510_SERIES"),"Brother raster")
        XCTAssertNil(DriverCatalog.recommend(formats:["application/octet-stream"],model:"Brother DCP-15100"))
        XCTAssertNil(DriverCatalog.recommend(formats:["application/vnd.hp-PCLXL"],model:"HP generic queue"))
        XCTAssertEqual(DriverCatalog.recommend(formats:["application/vnd.hp-PCL"],model:"HP legacy laser"),"PCL 5 monochrome")
        XCTAssertEqual(DriverCatalog.recommend(formats:["application/postscript"],model:"Generic PostScript server"),"PostScript")
    }
}
