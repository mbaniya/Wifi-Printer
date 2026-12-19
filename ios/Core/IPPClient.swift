// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Security
import CryptoKit

private final class PrinterSessionDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let config: PrinterConfiguration
    private let lock = NSLock()
    private var fingerprint: String?
    init(_ config: PrinterConfiguration) { self.config = config }
    var observedFingerprint: String? { lock.lock(); defer { lock.unlock() }; return fingerprint }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        handle(challenge, completionHandler)
    }
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        handle(challenge, completionHandler)
    }
    private func handle(_ challenge: URLAuthenticationChallenge,
                        _ complete: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard space.host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn:"[]")) == config.host.lowercased(), space.port == config.port else {
            complete(.cancelAuthenticationChallenge, nil); return
        }
        switch space.authenticationMethod {
        case NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest:
            guard config.auth != .none, challenge.previousFailureCount == 0,
                  config.transport == .ipps || config.allowPlain else {
                complete(.cancelAuthenticationChallenge, nil); return
            }
            complete(.useCredential, URLCredential(user: config.username, password: config.password, persistence: .none))
        case NSURLAuthenticationMethodServerTrust:
            guard let trust = space.serverTrust,
                  let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
                  let leaf = chain.first else { complete(.cancelAuthenticationChallenge,nil); return }
            let digest = SHA256.hash(data: SecCertificateCopyData(leaf) as Data)
                .map { String(format:"%02x", $0) }.joined()
            lock.lock(); fingerprint = digest; lock.unlock()
            if !config.normalizedFingerprint.isEmpty {
                // Exact certificate pin only. The user verifies it independently before opting in.
                if digest == config.normalizedFingerprint {
                    complete(.useCredential, URLCredential(trust: trust))
                } else { complete(.cancelAuthenticationChallenge, nil) }
            } else { complete(.performDefaultHandling, nil) }
        default: complete(.performDefaultHandling, nil)
        }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        // Do not forward credentials or submitted documents to a different URL.
        completionHandler(nil)
    }
}
public enum IPPClient {
    public static func send(_ config: PrinterConfiguration, operation: IPPOperation,
                            jobID: Int? = nil, jobName: String = "WiFi Printer", document: Data? = nil) async throws -> IPPResponse {
        _ = try config.validated()
        let requestID = UInt32.random(in: 1...UInt32(Int32.max))
        var request = URLRequest(url: try config.url(asIPP: false))
        request.httpMethod = "POST"
        request.timeoutInterval = operation == .printJob ? 120 : 25
        request.setValue("application/ipp", forHTTPHeaderField: "Content-Type")
        request.setValue("application/ipp", forHTTPHeaderField: "Accept")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if config.auth == .basic {
            let credential = Data("\(config.username):\(config.password)".utf8).base64EncodedString()
            request.setValue("Basic \(credential)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try IPPCodec.request(config, operation: operation, requestID: requestID,
                                               jobID: jobID, jobName: jobName, document: document)
        let settings = URLSessionConfiguration.ephemeral
        settings.urlCredentialStorage = nil
        settings.httpCookieStorage = nil
        settings.urlCache = nil
        let delegate = PrinterSessionDelegate(config)
        let session = URLSession(configuration: settings, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: request) }
        catch {
            var message = error.localizedDescription
            if let fingerprint = delegate.observedFingerprint {
                message += "\nObserved TLS certificate SHA-256: \(fingerprint)\nVerify this against the printer's certificate through a trusted source before entering a pin."
            }
            if operation == .printJob {
                message += "\nSubmission outcome is unknown. Check the printer before retrying to avoid duplicate pages."
            }
            throw PrintError.message(message)
        }
        guard let http = response as? HTTPURLResponse else { throw PrintError.message("No HTTP response from printer.") }
        guard http.statusCode == 200 else {
            var message = "HTTP \(http.statusCode) — \(HTTPURLResponse.localizedString(forStatusCode: http.statusCode))."
            if let challenge = http.value(forHTTPHeaderField: "WWW-Authenticate") {
                let scheme = challenge.split(separator: " ").first ?? ""
                message += "\nAuthentication requested: \(scheme)."
            }
            if http.statusCode == 401 || http.statusCode == 403 {
                message += "\nCheck the print-sharing username/password and try the other authentication mode. The router may require TLS."
            }
            if http.statusCode == 426 { message += "\nThe server requires encryption. Try IPPS." }
            throw PrintError.message(message)
        }
        guard http.mimeType?.lowercased() == "application/ipp" else {
            throw PrintError.message("HTTP 200, but the server did not return application/ipp. Check the printer queue path.")
        }
        return try IPPCodec.parseResponse(data, expectedRequestID: requestID, operation: operation, expectedJobID: jobID)
    }
}
