import XCTest
@testable import PrintCore

final class RouterDiscoveryTests: XCTestCase {
    func testAnonymousLookupRequiresConsentAndPrivateGateway() throws {
        XCTAssertThrowsError(try RouterDiscovery.query(host: "192.168.2.1", consent: false))
        for host in ["1.1.1.1","172.32.0.1","169.254.5.1","printer.local","10.0.0.256","127.0.0.1"] {
            XCTAssertThrowsError(try RouterDiscovery.query(host:host, consent:true))
        }
        for host in ["10.0.0.1","172.31.1.1","192.168.2.1"] {
            let c = try RouterDiscovery.query(host:host, consent:true)
            XCTAssertEqual(try c.url(asIPP:false).absoluteString, "http://"+host+":631/")
            XCTAssertTrue(c.auth == .none && c.username.isEmpty && c.password.isEmpty)
            let bytes = try IPPCodec.request(c,operation:.getPrinters,requestID:1)
            XCTAssertEqual(Array(bytes.prefix(4)), [1,1,0x40,2])
            XCTAssertEqual(bytes.last,3)
        }
    }
    func testRouterQueueIdentityAndDuplicates() {
        let values = ["ipp://localhost/printers/A","ipp://router.local/printers/A",
                      "http://router:631/ipp/print","ipp://router/","ipp://router/../other",
                      "ipps://router/secure","ipp://router//other","ipp://router/q%0A",
                      "ipp://user@router/q","ipp://router/q?wrong","file:///other"]
        XCTAssertEqual(RouterDiscovery.paths(values), ["/ipp/print","/printers/A"])
    }
}
