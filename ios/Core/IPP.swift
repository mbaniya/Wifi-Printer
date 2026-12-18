// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

public enum PrintError: LocalizedError {
    case message(String)
    public var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
public enum PrinterProtocol: String, CaseIterable, Identifiable, Sendable {
    case ipp = "IPP (HTTP)"
    case ipps = "IPPS (TLS)"
    public var id: String { rawValue }
}
public enum Authentication: String, CaseIterable, Identifiable, Sendable {
    case challenge = "Automatic (Basic / Digest)"
    case basic = "Preemptive Basic"
    case none = "None"
    public var id: String { rawValue }
}
public enum PrintFormat: String, CaseIterable, Identifiable, Sendable {
    case raw = "application/vnd.cups-raw"
    case octet = "application/octet-stream"
    case pdf = "application/pdf"
    case pwg = "image/pwg-raster"
    case urf = "image/urf"
    case pcl = "application/vnd.hp-PCL"
    case postscript = "application/postscript"
    public var id: String { rawValue }
}
public struct PrinterConfiguration: Sendable {
    public let host: String
    public let port: Int
    public let path: String
    public let transport: PrinterProtocol
    public let auth: Authentication
    public let username: String
    public let password: String
    public let allowPlain: Bool
    public let fingerprint: String
    public let format: PrintFormat
    public var sides: String?
    public var colorMode: String?
    public var media: String?

    public init(host: String, port: Int, path: String, transport: PrinterProtocol,
                auth: Authentication, username: String, password: String,
                allowPlain: Bool, fingerprint: String, format: PrintFormat) {
        self.host = host; self.port = port; self.path = path; self.transport = transport
        self.auth = auth; self.username = username; self.password = password
        self.allowPlain = allowPlain; self.fingerprint = fingerprint; self.format = format
    }
    public func validateAddress() throws {
        let pieces = host.split(separator: ".", omittingEmptySubsequences: false)
        let octets = pieces.compactMap { UInt8($0) }
        let ipv4 = pieces.count == 4 && octets.count == 4 &&
              pieces.map({ String($0) }) == octets.map({ String($0) }) &&
              (octets[0] == 10 || (octets[0] == 192 && octets[1] == 168) ||
              (octets[0] == 172 && (16...31).contains(octets[1])) || (octets[0] == 169 && octets[1] == 254))
        let h = host.lowercased()
        let mdns = h.hasSuffix(".local") && h.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 46 }
        let ipv6 = (h.hasPrefix("fc") || h.hasPrefix("fd") || h.hasPrefix("fe80:")) && h.contains(":") && h.utf8.allSatisfy { (97...102).contains($0) || (48...57).contains($0) || $0 == 58 }
        guard ipv4 || mdns || ipv6, (1...65535).contains(port) else { throw PrintError.message("Enter a private IPv4, local IPv6 or .local printer address.") }
    }
    public func validated() throws -> Self {
        try validateAddress()
        guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !path.contains("?"), !path.contains("#"), !path.contains(".."),
              path.utf8.count <= 500 else { throw PrintError.message("Invalid port or printer queue path.") }
        if transport == .ipp && !allowPlain {
            throw PrintError.message("Confirm unencrypted IPP on your private Wi-Fi, or select IPPS.")
        }
        if auth != .none && (username.isEmpty || username.contains(":") || password.isEmpty) {
            throw PrintError.message("Enter the printer-sharing username and password.")
        }
        if !fingerprint.isEmpty && (normalizedFingerprint.count != 64 ||
            !normalizedFingerprint.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })) {
            throw PrintError.message("The SHA-256 certificate fingerprint must contain 64 hexadecimal characters.")
        }
        return self
    }
    public var normalizedFingerprint: String {
        fingerprint.lowercased().filter { !$0.isWhitespace && $0 != ":" }
    }
    public func url(asIPP: Bool) throws -> URL {
        _ = try validated()
        var c = URLComponents()
        c.scheme = asIPP ? (transport == .ipps ? "ipps" : "ipp") : (transport == .ipps ? "https" : "http")
        c.host = host.contains(":") ? "[\(host)]" : host
        c.port = port
        c.path = "/" + path.drop(while: { $0 == "/" })
        guard let url = c.url else { throw PrintError.message("Invalid printer address.") }
        return url
    }
}

public struct IPPAttribute: Equatable, Sendable {
    public let group: UInt8
    public let groupIndex: Int
    public let tag: UInt8
    public let name: String
    public let value: Data
    public var text: String {
        if (tag == 0x21 || tag == 0x23) && value.count == 4 {
            let number = value.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            return String(Int32(bitPattern: number))
        }
        if tag == 0x22 && value.count == 1 { return value.first == 0 ? "false" : "true" }
        return String(decoding: value, as: UTF8.self)
    }
}
public struct IPPResponse: Sendable {
    public let status: UInt16
    public let requestID: UInt32
    public let attributes: [IPPAttribute]
    public var accepted: Bool { status < 0x0100 }
    public var statusCode: String { String(format: "0x%04X", status) }
    public func values(_ name: String) -> [String] {
        attributes.filter { $0.name == name }.map(\.text)
    }
    public var jobs: [RemotePrintJob] {
        let grouped = Dictionary(grouping: attributes.filter { $0.group == 2 }, by: \.groupIndex)
        return grouped.keys.sorted().compactMap { key in
            guard let attrs = grouped[key], let id = attrs.first(where: { $0.name == "job-id" }).flatMap({ Int($0.text) }), id > 0 else { return nil }
            let state = attrs.first(where: { $0.name == "job-state" }).flatMap { Int($0.text) }
            return RemotePrintJob(id: id, name: attrs.first(where: { $0.name == "job-name" })?.text ?? "Job \(id)", state: state)
        }
    }
    public var jobID: Int? { values("job-id").first.flatMap(Int.init) }
    public var jobState: String? {
        guard let state = values("job-state").first else { return nil }
        return ["3":"Pending", "4":"Held", "5":"Processing", "6":"Stopped", "7":"Canceled",
                "8":"Aborted", "9":"Completed"][state] ?? state
    }
    public var explanation: String {
        let known: [UInt16:String] = [
            0x0000:"Successful", 0x0001:"Successful with ignored/substituted attributes",
            0x0002:"Successful with conflicting attributes", 0x0400:"Bad request",
            0x0401:"Forbidden", 0x0402:"Authentication required", 0x0403:"Not authorized",
            0x0404:"Not possible", 0x0406:"Not found", 0x040A:"Document format not supported",
            0x040B:"Attributes or values not supported", 0x0500:"Server internal error",
            0x0501:"Operation not supported", 0x0502:"Service unavailable",
            0x0503:"IPP version not supported", 0x0506:"Printer not accepting jobs",
            0x0507:"Server busy"]
        var lines = ["IPP \(statusCode) — \(known[status] ?? (accepted ? "Accepted" : "Rejected"))"]
        let relevant = ["status-message", "printer-name", "printer-info", "printer-make-and-model",
                        "sides-supported", "print-color-mode-supported", "printer-state", "printer-state-reasons", "printer-is-accepting-jobs",
                        "document-format-supported", "uri-authentication-supported", "uri-security-supported",
                        "job-id", "job-state", "job-state-reasons", "job-state-message"]
        for name in relevant {
            let vals = values(name)
            if !vals.isEmpty { lines.append("\(name): \(vals.joined(separator: ", "))") }
        }
        if let state = jobState { lines.append("Job status: \(state)") }
        return lines.joined(separator: "\n")
    }
}
public struct RemotePrintJob: Identifiable, Sendable {
    public let id: Int
    public let name: String
    public let state: Int?
    public var canCancel: Bool { [3, 4, 5, 6].contains(state ?? -1) }
    public var status: String { [3:"Pending",4:"Held",5:"Processing",6:"Stopped",7:"Canceled",8:"Aborted",9:"Completed"][state ?? -1] ?? "Unknown" }
}
public enum IPPOperation: UInt16, Sendable {
    case printJob = 0x0002
    case validateJob = 0x0004
    case cancelJob = 0x0008
    case getJobAttributes = 0x0009
    case getJobs = 0x000A
    case getPrinterAttributes = 0x000B
    case getPrinters = 0x4002
}
public enum IPPCodec {
    private static func u16(_ n: UInt16) -> Data {
        Data([UInt8(truncatingIfNeeded: n >> 8), UInt8(truncatingIfNeeded: n)])
    }
    private static func u32(_ n: UInt32) -> Data {
        Data([UInt8(truncatingIfNeeded: n >> 24), UInt8(truncatingIfNeeded: n >> 16),
              UInt8(truncatingIfNeeded: n >> 8), UInt8(truncatingIfNeeded: n)])
    }
    private static func attr(_ tag: UInt8, _ name: String, _ value: Data) throws -> Data {
        let key = Data(name.utf8)
        guard key.count <= Int(UInt16.max), value.count <= Int(UInt16.max) else {
            throw PrintError.message("IPP attribute is too long.")
        }
        return Data([tag]) + u16(UInt16(key.count)) + key + u16(UInt16(value.count)) + value
    }
    public static func request(_ config: PrinterConfiguration, operation: IPPOperation,
                               requestID: UInt32, jobID: Int? = nil, jobName: String = "WiFi Printer",
                               document: Data? = nil) throws -> Data {
        let uri = try config.url(asIPP: true).absoluteString
        var data = Data([1, 1]) + u16(operation.rawValue) + u32(requestID) + Data([1])
        func string(_ tag: UInt8, _ name: String, _ text: String) throws {
            data += try attr(tag, name, Data(text.utf8))
        }
        try string(0x47, "attributes-charset", "utf-8")
        try string(0x48, "attributes-natural-language", "en")
        if operation != .getPrinters { try string(0x45, "printer-uri", uri) }
        if operation == .getJobAttributes || operation == .cancelJob {
            guard let id = jobID, id > 0, id <= Int(Int32.max) else { throw PrintError.message("Invalid job ID.") }
            data += try attr(0x21, "job-id", u32(UInt32(id)))
        }
        try string(0x42, "requesting-user-name", config.username.isEmpty ? "mobile" : config.username)
        switch operation {
        case .printJob, .validateJob:
            try string(0x42, "job-name", String(jobName.prefix(120)))
            try string(0x49, "document-format", config.format.rawValue)
            if config.format == .pdf, config.sides != nil || config.colorMode != nil || config.media != nil {
                data.append(2)
                if let sides = config.sides { try string(0x44,"sides",sides) }
                if let color = config.colorMode { try string(0x44,"print-color-mode",color) }
                if let media = config.media { try string(0x44,"media",media) }
            }
        case .cancelJob: break
        case .getJobs:
            try string(0x44, "which-jobs", "not-completed")
            data += try attr(0x22, "my-jobs", Data([1]))
            try string(0x44, "requested-attributes", "job-id")
            data += try attr(0x44, "", Data("job-name".utf8))
            data += try attr(0x44, "", Data("job-state".utf8))
        case .getPrinterAttributes, .getJobAttributes, .getPrinters:
            try string(0x44, "requested-attributes", "all")
        }
        data.append(3)
        if operation == .printJob {
            guard let document, !document.isEmpty else { throw PrintError.message("No printer-ready data.") }
            data += document
        }
        return data
    }
    public static func parse(_ data: Data, expectedRequestID: UInt32) throws -> IPPResponse {
        let b = [UInt8](data)
        guard b.count >= 9, b[0] == 1 || b[0] == 2 else { throw PrintError.message("Invalid IPP response.") }
        let status = UInt16(b[2]) << 8 | UInt16(b[3])
        let id = b[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard expectedRequestID == id else { throw PrintError.message("Unexpected IPP response ID.") }
        var i = 8
        var group: UInt8 = 0
        var groupIndex = 0
        var previous = ""
        var attributes: [IPPAttribute] = []
        func take16() throws -> Int {
            guard i+2 <= b.count else { throw PrintError.message("Truncated IPP attribute.") }
            defer { i += 2 }
            return Int(b[i])*256 + Int(b[i+1])
        }
        while i < b.count {
            let tag = b[i]; i += 1
            if tag == 3 { return IPPResponse(status: status, requestID: id, attributes: attributes) }
            if tag < 0x10 { group = tag; groupIndex += 1; previous = ""; continue }
            let length = try take16()
            guard i+length <= b.count else { throw PrintError.message("Truncated IPP attribute name.") }
            if length > 0 { previous = String(decoding: b[i..<i+length], as: UTF8.self) }
            i += length
            let size = try take16()
            guard i+size <= b.count else { throw PrintError.message("Truncated IPP attribute value.") }
            attributes.append(IPPAttribute(group: group, groupIndex: groupIndex, tag: tag, name: previous, value: Data(b[i..<i+size])))
            i += size
        }
        throw PrintError.message("Missing IPP end-of-attributes marker.")
    }
}
