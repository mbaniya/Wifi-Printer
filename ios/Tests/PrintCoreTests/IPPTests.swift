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
            XCTAssertEqual(parsed.values("copies"), ["1"])
            XCTAssertEqual(parsed.values("printer-uri"),["ipp://192.168.0.2:631/printers/BROTHER_TEST"])
            XCTAssertEqual(request.suffix(payload.count),payload)
            XCTAssertFalse(String(decoding:request,as:UTF8.self).contains("fixture-secret"))
            let validation = try IPPCodec.request(c, operation:.validateJob, requestID:92)
            XCTAssertEqual(validation.last,3)
            XCTAssertEqual(try IPPCodec.parse(validation,expectedRequestID:92).values("document-format"),[format.rawValue])
            XCTAssertEqual(try IPPCodec.parse(validation,expectedRequestID:92).values("copies"), ["1"])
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
    func testQueueAndCancelRequests() throws {
        let get = try IPPCodec.request(config(), operation: .getJobs, requestID: 42)
        XCTAssertEqual(Array(get.prefix(4)), [1, 1, 0, 10])
        let parsed = try IPPCodec.parse(get, expectedRequestID: 42)
        XCTAssertEqual(parsed.values("my-jobs"), ["true"])
        XCTAssertEqual(parsed.values("which-jobs"), ["not-completed"])
        XCTAssertEqual(parsed.values("requested-attributes"), ["job-id", "job-name", "job-state", "job-uri", "job-uuid", "time-at-creation"])
        let cancel = try IPPCodec.request(config(), operation: .cancelJob, requestID: 43, jobID: 12)
        XCTAssertEqual(Array(cancel.prefix(4)), [1, 1, 0, 8])
        XCTAssertEqual(try IPPCodec.parse(cancel, expectedRequestID: 43).jobID, 12)
        XCTAssertThrowsError(try IPPCodec.request(config(), operation: .cancelJob, requestID: 43))
        XCTAssertThrowsError(try IPPCodec.request(config(), operation: .cancelJob, requestID: 43, jobID: -1))
    }
    func testSeparateJobGroups() throws {
        var body = Data([1, 1, 0, 0, 0, 0, 0, 42])
        func attr(_ tag: UInt8, _ name: String, _ value: Data) -> Data {
            let key = Data(name.utf8)
            return Data([tag, 0, UInt8(key.count)]) + key + Data([0, UInt8(value.count)]) + value
        }
        for (id, state, name) in [(UInt8(11), UInt8(3), "Pending job"), (UInt8(12), UInt8(5), "Processing job")] {
            body.append(2)
            body += attr(0x21, "job-id", Data([0, 0, 0, id]))
            body += attr(0x23, "job-state", Data([0, 0, 0, state]))
            body += attr(0x42, "job-name", Data(name.utf8))
        }
        body.append(3)
        let response = try IPPCodec.parse(body, expectedRequestID: 42)
        XCTAssertEqual(try response.queueJobs().map(\.id), [11, 12])
        XCTAssertEqual(try response.queueJobs().map(\.status), ["Pending", "Processing"])
        XCTAssertEqual(try response.queueJobs().map(\.name), ["Pending job", "Processing job"])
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

    private func attribute(_ tag: UInt8, _ name: String, _ bytes: Data) -> Data {
        Data([tag, 0, UInt8(name.utf8.count)]) + Data(name.utf8) + Data([0, UInt8(bytes.count)]) + bytes
    }
    private func envelope(status: UInt16 = 0) -> Data {
        var data = Data([1, 1, UInt8(status >> 8), UInt8(truncatingIfNeeded: status), 0, 0, 0, 42, 1])
        data += attribute(0x47, "attributes-charset", Data("utf-8".utf8))
        data += attribute(0x48, "attributes-natural-language", Data("en".utf8))
        return data
    }
    private func jobGroup(id: UInt8 = 12, state: UInt8 = 3, name: String = "Fixture", created: UInt8 = 10) -> Data {
        var data = Data([2])
        data += attribute(0x21, "job-id", Data([0, 0, 0, id]))
        data += attribute(0x23, "job-state", Data([0, 0, 0, state]))
        data += attribute(0x42, "job-name", Data(name.utf8))
        data += attribute(0x21, "time-at-creation", Data([0, 0, 0, created]))
        return data
    }
    private func snapshot(_ groups: Data, config: PrinterConfiguration) throws -> PrinterQueueSnapshot {
        let response = try IPPCodec.parseResponse(envelope() + groups + Data([3]),
            expectedRequestID: 42, operation: .getJobs)
        return try PrinterQueueSnapshot(response, config: config)
    }
    func testDuplicateJobIdentifiersRejectEntireQueue() throws {
        let groups = jobGroup(id: 12) + jobGroup(id: 12, name: "Other")
        XCTAssertThrowsError(try snapshot(groups, config: config())) {
            XCTAssertTrue($0.localizedDescription.contains("Duplicate job identifier"))
        }
        let duplicateAttribute = jobGroup() + attribute(0x21, "job-id", Data([0, 0, 0, 12]))
        XCTAssertThrowsError(try snapshot(duplicateAttribute, config: config()))
        var continuedID = Data([2])
        continuedID += attribute(0x21, "job-id", Data([0, 0, 0, 12]))
        continuedID += attribute(0x21, "", Data([0, 0, 0, 12]))
        XCTAssertThrowsError(try snapshot(continuedID, config: config()))
        let invalidID = jobGroup(id: 0)
        XCTAssertThrowsError(try snapshot(invalidID, config: config()))
        XCTAssertThrowsError(try snapshot(Data([2]), config: config()))
        let valid = try snapshot(jobGroup(id: 12) + jobGroup(id: 13), config: config())
        XCTAssertEqual(valid.jobs.map(\.id), [12, 13])
        XCTAssertEqual(try snapshot(Data(), config: config()).jobs.count, 0)
    }
    func testQueueScopeAndFreshness() throws {
        let origin = config()
        let original = try snapshot(jobGroup(), config: origin)
        let selection = try XCTUnwrap(original.jobs.first)
        XCTAssertTrue(original.permitsCancellation(of: selection, config: origin))
        let other = config(host: "192.168.1.55")
        XCTAssertFalse(original.permitsCancellation(of: selection, config: other))
        XCTAssertFalse(try snapshot(jobGroup(), config: other).permitsCancellation(of: selection, config: other))
        XCTAssertFalse(original.permitsCancellation(of: selection, config: PrinterConfiguration(
            host: origin.host, port: origin.port, path: "/printers/different", transport: origin.transport,
            auth: origin.auth, username: origin.username, password: origin.password, allowPlain: true,
            fingerprint: origin.fingerprint, format: origin.format)))
        XCTAssertFalse(original.permitsCancellation(of: selection, config: PrinterConfiguration(
            host: origin.host, port: origin.port, path: origin.path, transport: origin.transport,
            auth: origin.auth, username: origin.username, password: "new-password", allowPlain: true,
            fingerprint: origin.fingerprint, format: origin.format)))
        XCTAssertFalse(original.identity.description.contains(origin.password))
        XCTAssertTrue(try snapshot(jobGroup(state: 5), config: origin).permitsCancellation(of: selection, config: origin))
        XCTAssertFalse(try snapshot(jobGroup(state: 9), config: origin).permitsCancellation(of: selection, config: origin))
        XCTAssertFalse(try snapshot(jobGroup(name: "Reused ID"), config: origin).permitsCancellation(of: selection, config: origin))
        XCTAssertFalse(try snapshot(jobGroup(created: 11), config: origin).permitsCancellation(of: selection, config: origin))
        XCTAssertFalse(try snapshot(Data(), config: origin).permitsCancellation(of: selection, config: origin))
    }
    func testCancelAcknowledgementValidation() throws {
        let ok = envelope() + Data([3])
        XCTAssertTrue(try IPPCodec.parseResponse(ok, expectedRequestID: 42, operation: .cancelJob, expectedJobID: 12).accepted)
        let rejected = envelope(status: 0x0406) + Data([3])
        XCTAssertFalse(try IPPCodec.parseResponse(rejected, expectedRequestID: 42, operation: .cancelJob, expectedJobID: 12).accepted)
        let echo = envelope() + jobGroup(id: 12) + Data([3])
        XCTAssertTrue(try IPPCodec.parseResponse(echo, expectedRequestID: 42, operation: .cancelJob, expectedJobID: 12).accepted)
        XCTAssertThrowsError(try IPPCodec.parseResponse(echo, expectedRequestID: 42, operation: .cancelJob, expectedJobID: 13))
        XCTAssertThrowsError(try IPPCodec.parseResponse(ok, expectedRequestID: 43, operation: .cancelJob))
        XCTAssertThrowsError(try IPPCodec.parseResponse(ok.dropLast(), expectedRequestID: 42, operation: .cancelJob))
        XCTAssertThrowsError(try IPPCodec.parseResponse(ok + Data([1]), expectedRequestID: 42, operation: .cancelJob))
        XCTAssertThrowsError(try IPPCodec.parseResponse(Data([1,1,0,0,0,0,0,42,3]), expectedRequestID: 42, operation: .cancelJob))
        var invalidVersion = ok
        invalidVersion[1] = 99
        XCTAssertThrowsError(try IPPCodec.parseResponse(invalidVersion, expectedRequestID: 42, operation: .cancelJob))
    }
    func testPrintAcknowledgementRequiresJobIdentityAndState() throws {
        let uri = attribute(0x45, "job-uri", Data("ipp://192.168.1.1/jobs/12".utf8))
        let response = envelope() + jobGroup() + uri + Data([3])
        XCTAssertTrue(try IPPCodec.parseResponse(response, expectedRequestID: 42, operation: .printJob).accepted)
        XCTAssertThrowsError(try IPPCodec.parseResponse(envelope() + jobGroup() + Data([3]), expectedRequestID: 42, operation: .printJob))
        XCTAssertThrowsError(try IPPCodec.parseResponse(envelope() + Data([3]), expectedRequestID: 42, operation: .printJob))
    }

}
