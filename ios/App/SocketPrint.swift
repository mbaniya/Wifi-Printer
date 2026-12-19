import Foundation
import Network

enum SocketPrint {
    private final class Session {
        let connection: NWConnection
        let worker = DispatchQueue(label:"wifi-printer-socket")
        init(_ host: String, _ port: Int) throws {
            guard (1...65535).contains(port), let p = NWEndpoint.Port(rawValue:UInt16(port)) else { throw PrintError.message("Invalid port.") }
            connection = NWConnection(host:NWEndpoint.Host(host),port:p,using:.tcp)
        }
        func open() throws {
            let semaphore = DispatchSemaphore(value:0)
            var success = false
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready: success = true; semaphore.signal()
                case .failed, .cancelled: semaphore.signal()
                default: break
                }
            }
            connection.start(queue:worker)
            guard semaphore.wait(timeout:.now()+8) == .success, success else { connection.cancel(); throw PrintError.message("Cannot reach printer port.") }
            connection.stateUpdateHandler = nil
        }
        func send(_ data: Data) throws {
            let semaphore = DispatchSemaphore(value:0); var failure: NWError?
            connection.send(content:data,completion:.contentProcessed { error in failure = error; semaphore.signal() })
            guard semaphore.wait(timeout:.now()+60) == .success, failure == nil else { throw PrintError.message("Socket submission failed; check printer before retrying.") }
        }
        func ack() throws {
            let semaphore = DispatchSemaphore(value:0); var ok = false
            connection.receive(minimumIncompleteLength:1,maximumLength:1) { data,_,_,error in ok = data?.first == 0 && error == nil; semaphore.signal() }
            guard semaphore.wait(timeout:.now()+15) == .success, ok else { throw PrintError.message("LPD rejected command or timed out.") }
        }
        deinit { connection.cancel() }
    }
    static func check(host: String, port: Int) throws {
        let s = try Session(host,port); try s.open()
    }
    static func submit(host: String, port: Int, queue: String, lpr: Bool, data: Data) throws {
        guard !data.isEmpty, data.count <= 48*1024*1024 else { throw PrintError.message("Invalid printer-ready job size.") }
        let q = String(queue.drop(while:{$0 == "/"}))
        if lpr {
            guard !q.isEmpty, q.utf8.count <= 127, q.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else { throw PrintError.message("Enter an LPD queue name.") }
        }
        let s = try Session(host,port); try s.open()
        if !lpr { try s.send(data); return }
        func command(_ code: UInt8,_ text: String) throws { try s.send(Data([code])+Data((text+"\n").utf8)); try s.ack() }
        try command(2,q)
        let id = String(format:"%03d",Int.random(in:0...999))+"mobile", df = "dfA"+id, cf = "cfA"+id
        let control = Data("Hmobile\nPmobile\nJWiFiPrinter\nl\(df)\nU\(df)\nNdocument\n".utf8)
        try command(3,"\(data.count) \(df)"); try s.send(data+Data([0])); try s.ack()
        try command(2,"\(control.count) \(cf)"); try s.send(control+Data([0])); try s.ack()
    }
}
