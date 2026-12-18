import Foundation
import XCTest
@testable import PrintCore
final class IPPTests: XCTestCase {
    func config(host: String = "192.168.1.254", allowed: Bool = true) -> PrinterConfiguration {
        PrinterConfiguration(host: host, port: 631, path: "/printers/test", transport: .ipp,
                             auth: .challenge, username: "user", password: "pass",
                             allowPlain: allowed, fingerprint: "", format: .raw)
    }
    func testAddress() throws {
        XCTAssertEqual(try config().url(asIPP: true).absoluteString, "ipp://192.168.1.254:631/printers/test")
        XCTAssertEqual(try config().url(asIPP: false).absoluteString, "http://192.168.1.254:631/printers/test")
        XCTAssertThrowsError(try config(host:"1.1.1.1").validated())
        XCTAssertThrowsError(try config(allowed:false).validated())
    }
    func testRequest() throws {
        let payload = Data([0,1,2,3,4])
        let data = try IPPCodec.request(config(), operation: .printJob, requestID: 42, document: payload)
        XCTAssertEqual(Array(data.prefix(9)), [1,1,0,2,0,0,0,42,1])
        XCTAssertEqual(data.suffix(5), payload)
        XCTAssertTrue(String(decoding:data, as:UTF8.self).contains("application/vnd.cups-raw"))
        XCTAssertFalse(String(decoding:data, as:UTF8.self).contains("pass"))
    }
    func testBrotherBinaryAndCUPSRawRemainDistinct() throws {
        // Synthetic bytes only: never submit this fixture to a physical printer.
        let payload = Data([0x1b, 0x40, 0x0c, 0x00])
        for format in [PrintFormat.octet, .raw] {
            let c = PrinterConfiguration(host:"192.168.0.2",port:631,path:"/printers/BROTHER_TEST",
                transport:.ipp,auth:.basic,username:"fixture",password:"fixture-secret",
                allowPlain:true,fingerprint:"",format:format)
            let request = try IPPCodec.request(c, operation:.printJob, requestID:91, document:payload)
            let parsed = try IPPCodec.parse(request,expectedRequestID:91)
            XCTAssertEqual(parsed.values("document-format"),[format.rawValue])
            XCTAssertEqual(parsed.values("printer-uri"),["ipp://192.168.0.2:631/printers/BROTHER_TEST"])
            XCTAssertEqual(request.suffix(payload.count),payload)
            XCTAssertFalse(String(decoding:request,as:UTF8.self).contains("fixture-secret"))
            let validation = try IPPCodec.request(c, operation:.validateJob, requestID:92)
            XCTAssertEqual(validation.last,3)
            XCTAssertEqual(try IPPCodec.parse(validation,expectedRequestID:92).values("document-format"),[format.rawValue])
        }
    }
    func testPDFJobOptions() throws {
        var c = PrinterConfiguration(host:"192.168.0.2",port:631,path:"/ipp/print",transport:.ipps,
            auth:.none,username:"",password:"",allowPlain:false,fingerprint:"",format:.pdf)
        c.sides = "two-sided-long-edge"; c.colorMode = "color"; c.media = "iso_a5_148x210mm"
        let request = try IPPCodec.request(c, operation:.validateJob,requestID:7)
        let parsed = try IPPCodec.parse(request,expectedRequestID:7)
        XCTAssertEqual(parsed.values("sides"),["two-sided-long-edge"])
        XCTAssertEqual(parsed.values("media"),["iso_a5_148x210mm"])
        XCTAssertEqual(parsed.attributes.first { $0.name == "print-color-mode" }?.group,2)
    }
    func testResponse() throws {
        var body = Data([1,1,0,0,0,0,0,42,2,0x21,0,6]) + Data("job-id".utf8)
        body += Data([0,4,0,0,0,17,0x23,0,9]) + Data("job-state".utf8) + Data([0,4,0,0,0,9,3])
        let response = try IPPCodec.parse(body, expectedRequestID:42)
        XCTAssertTrue(response.accepted)
        XCTAssertEqual(response.jobID,17)
        XCTAssertEqual(response.jobState,"Completed")
        XCTAssertThrowsError(try IPPCodec.parse(body.dropLast(),expectedRequestID:42))
        XCTAssertThrowsError(try IPPCodec.parse(body,expectedRequestID:43))
    }
}
