import SwiftUI
import Foundation

private final class ScannerSearch: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published var devices = [String:URL]()
    private var browsers = [NetServiceBrowser]()
    private var services = [NetService]()
    func start() {
        stop()
        devices.removeAll()
        for type in ["_uscans._tcp.", "_uscan._tcp."] {
            let browser = NetServiceBrowser()
            browsers.append(browser)
            browser.delegate = self
            browser.searchForServices(ofType:type,inDomain:"local.")
        }
    }
    func stop() {
        browsers.forEach { $0.stop() }
        services.forEach { $0.stop() }
        services.removeAll()
        browsers.removeAll()
    }
    func netServiceBrowser(_ browser:NetServiceBrowser,didFind service:NetService,moreComing:Bool) {
        services.append(service)
        service.delegate=self
        service.resolve(withTimeout:6)
    }
    func netServiceBrowser(_ browser:NetServiceBrowser,didRemove service:NetService,moreComing:Bool) {
        devices.removeValue(forKey:key(service))
    }
    private func key(_ s:NetService)->String {
        s.name + (s.type.hasPrefix("_uscans.") ? " · TLS" : " · HTTP")
    }
    func netServiceDidResolveAddress(_ s:NetService) {
        guard let host=s.hostName, host.lowercased().hasSuffix(".local."), (1...65535).contains(s.port) else { return }
        var url=URLComponents()
        url.host=String(host.dropLast())
        url.scheme=s.type.hasPrefix("_uscans.") ? "https":"http"
        url.port=s.port
        let txt=s.txtRecordData().map { NetService.dictionary(fromTXTRecord:$0) }
        let resource=txt?["rs"].flatMap { String(data:$0,encoding:.utf8) } ?? "eSCL"
        guard let path=resource.trimmingCharacters(in:CharacterSet(charactersIn:"/")).range(of:"^[a-zA-Z0-9_/-]+$",options:.regularExpression) else { return }
        let clean=resource.trimmingCharacters(in:CharacterSet(charactersIn:"/"))
        url.path="/"+String(clean[path])+"/ScanJobs"
        devices[key(s)]=url.url
    }
}

private final class Flatbed: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void) {
        completionHandler(nil)
    }
    func scan(_ endpoint:URL) async throws -> Data {
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource=60
        config.urlCredentialStorage=nil
        let session=URLSession(configuration:config,delegate:self,delegateQueue:nil)
        defer { session.invalidateAndCancel() }
        var post=URLRequest(url:endpoint)
        post.httpMethod="POST"
        post.setValue("text/xml; charset=utf-8",forHTTPHeaderField:"Content-Type")
        post.httpBody=Data(#"<?xml version="1.0" encoding="UTF-8"?><scan:ScanSettings xmlns:scan="http://schemas.hp.com/imaging/escl/2011/05/03" xmlns:pwg="http://www.pwg.org/schemas/2010/12/sm"><pwg:Version>2.0</pwg:Version><scan:Intent>Document</scan:Intent><pwg:InputSource>Platen</pwg:InputSource><scan:InputSource>Platen</scan:InputSource><pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat><scan:DocumentFormatExt>image/jpeg</scan:DocumentFormatExt><scan:ColorMode>RGB24</scan:ColorMode><scan:XResolution>300</scan:XResolution><scan:YResolution>300</scan:YResolution></scan:ScanSettings>"#.utf8)
        let (_,reply)=try await session.bytes(for:post)
        guard let header=reply as? HTTPURLResponse,header.statusCode==201,
              let location=header.value(forHTTPHeaderField:"Location"),
              let job=URL(string:location,relativeTo:endpoint)?.absoluteURL,
              job.path.hasPrefix(endpoint.path+"/"),job.lastPathComponent.range(of:"^[A-Za-z0-9_-]+$",options:.regularExpression) != nil
        else { throw URLError(.badServerResponse) }
        // Only use the job ID. Never follow a supplied hostname or redirect.
        let page=endpoint.appendingPathComponent(job.lastPathComponent).appendingPathComponent("NextDocument")
        for _ in 0..<12 {
            try Task.checkCancellation()
            let (bytes,response)=try await session.bytes(from:page)
            if (response as? HTTPURLResponse)?.statusCode==503 {
                try await Task.sleep(for:.seconds(1))
                continue
            }
            guard (response as? HTTPURLResponse)?.statusCode==200 else { throw URLError(.badServerResponse) }
            var image=Data()
            for try await byte in bytes {
                guard image.count<32*1024*1024 else { throw URLError(.dataLengthExceedsMaximum) }
                image.append(byte)
            }
            guard image.starts(with:[0xff,0xd8,0xff]) else { throw URLError(.cannotDecodeContentData) }
            return image
        }
        throw URLError(.timedOut)
    }
}

struct AirScanList: View {
    let finish:(Data)->Void
    @StateObject private var search=ScannerSearch()
    @State private var pending:URL?
    @State private var running:Task<Void,Never>?
    @State private var message="Place a page on the glass, then choose a scanner. Use a trusted Wi-Fi network."
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            List {
                Text(message)
                if running != nil { ProgressView("Scanning one page…") }
                ForEach(search.devices.keys.sorted(),id:\.self) { key in
                    Button { pending=search.devices[key] } label: { Label(key,systemImage:"scanner") }
                }.disabled(running != nil)
                if search.devices.isEmpty {
                    Text("Looking for AirScan devices. Check Local Network access. A USB router may share only printing.").foregroundStyle(.secondary)
                    Button("Search again") { search.start() }
                }
            }.navigationTitle("Printer Scan")
            .toolbar { Button("Close") { dismiss() } }
            .confirmationDialog("Scan the flatbed?",isPresented:Binding(get:{pending != nil},set:{if !$0 {pending=nil}}),titleVisibility:.visible,presenting:pending) { url in
                Button(url.scheme=="http" ? "Allow unencrypted scan once":"Scan page") {
                    running=Task {
                        defer { running=nil }
                        do {
                            let data=try await Flatbed().scan(url)
                            try Task.checkCancellation()
                            dismiss()
                            finish(data)
                        } catch { message="No page received. Check the scanner before trying again. This mode needs a 300 dpi colour JPEG flatbed." }
                    }
                }
            } message: { url in Text(url.host ?? "") }
        }.onAppear { search.start() }.onDisappear { search.stop(); running?.cancel() }
    }
}
