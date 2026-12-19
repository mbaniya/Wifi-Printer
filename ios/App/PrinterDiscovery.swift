import Foundation
import SwiftUI
import Network

struct DiscoveredPrinter: Identifiable {
    var id: String { "\(host):\(port)\(path)\(wire)\(secure)" }
    var name, host, path: String
    var port: Int
    var secure: Bool
    var wire: String
    var suggestedDriver: String?
    var advertisedFormats: String
}
final class PrinterDiscovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published var results: [DiscoveredPrinter] = []
    @Published var message = "Searching for advertised printers…"
    @Published private(set) var router: String?
    @Published private(set) var routerStatus = ""
    @Published private(set) var lookingUp = false
    @Published private(set) var routerResults: [DiscoveredPrinter] = []
    private var monitor: NWPathMonitor?
    private var request: Task<Void, Never>?
    private var browsers: [NetServiceBrowser] = []
    private var services: [NetService] = []
    func start() {
        stop(); results = []; message = "Searching for advertised printers…"
        let wifi = NWPathMonitor(requiredInterfaceType: .wifi)
        monitor = wifi
        wifi.pathUpdateHandler = { [weak self, weak wifi] path in
            let address = path.gateways.compactMap { endpoint -> String? in
                guard path.status == .satisfied, case .hostPort(.ipv4(let ip), _) = endpoint else { return nil }
                let host = ip.rawValue.map { String($0) }.joined(separator: ".")
                return RouterDiscovery.isPrivateGateway(host) ? host : nil
            }.first
            DispatchQueue.main.async {
                guard let self, let wifi, self.monitor === wifi else { return }
                self.clearLookup()
                self.router = address
            }
        }
        wifi.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self, weak wifi] in
            guard let self, let wifi, self.monitor === wifi, self.results.isEmpty else { return }
            self.message = "No printers found yet. Check Local Network access in Settings and join the printer’s Wi-Fi. USB print servers may require a router lookup or manual setup."
        }
        for type in ["_ipp._tcp.","_ipps._tcp.","_printer._tcp.","_pdl-datastream._tcp."] {
            let b = NetServiceBrowser(); b.delegate = self; browsers.append(b); b.searchForServices(ofType:type,inDomain:"local.")
        }
    }
    private func clearLookup() {
        request?.cancel()
        request = nil
        routerResults = []
        routerStatus = ""
        lookingUp = false
    }
    func stop() {
        monitor?.cancel()
        monitor = nil
        router = nil
        clearLookup()
        for b in browsers { b.delegate = nil; b.stop() }
        for s in services { s.delegate = nil; s.stop() }
        browsers = []
        services = []
    }
    func lookupApprovedRouter(_ address: String) {
        guard address == router, !lookingUp else { return }
        lookingUp = true
        routerResults = []
        routerStatus = "Looking for shared queues…"
        request = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { if !Task.isCancelled { self.lookingUp = false } }
            do {
                let config = try RouterDiscovery.query(host:address, consent:true)
                let response = try await IPPClient.send(config, operation:.getPrinters)
                guard !Task.isCancelled, self.router == address else { return }
                let paths = RouterDiscovery.paths(response.values("printer-uri-supported"))
                guard response.accepted, !paths.isEmpty else { throw PrintError.message("No shared queues") }
                self.routerResults = paths.map { path in
                    DiscoveredPrinter(name: String(path.split(separator:"/").last ?? "Printer"),
                        host:address, path:path, port:631, secure:false, wire:"IPP / IPPS",
                        suggestedDriver:nil, advertisedFormats:"")
                }
                self.routerStatus = "Select a queue and confirm the driver and login."
            } catch {
                guard !Task.isCancelled, self.router == address else { return }
                self.routerStatus = "No accessible queues. For authentication, IPPS or another port, use Manual setup → Find shared CUPS queues."
            }
        }
    }
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        guard browsers.contains(where: { $0 === browser }) else { return }
        services.append(service); service.delegate = self; service.resolve(withTimeout:5)
    }
    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        message = "Discovery unavailable. Check local network permission in iOS Settings, or use manual setup."
    }
    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        if results.isEmpty { message = "A service could not be resolved. Try again or use manual setup." }
    }
    func netServiceDidResolveAddress(_ sender: NetService) {
        guard services.contains(where: { $0 === sender }) else { return }
        guard let name = sender.hostName, sender.port > 0 else { return }
        let host = name.hasSuffix(".") ? String(name.dropLast()) : name
        let txt = sender.txtRecordData().map { NetService.dictionary(fromTXTRecord:$0) } ?? [:]
        let rp = txt["rp"].flatMap { String(data:$0,encoding:.utf8) } ?? (sender.type.contains("_printer.") ? "lp" : "ipp/print")
        let raw = sender.type.contains("pdl-datastream"), lpr = sender.type.contains("_printer.")
        let formats = txt["pdl"].flatMap { String(data:$0,encoding:.utf8) } ?? ""
        let model = txt["ty"].flatMap { String(data:$0,encoding:.utf8) } ?? sender.name
        let suggested = DriverCatalog.recommend(formats:formats.split(separator:",").map(String.init), model:model)
        let r = DiscoveredPrinter(name:sender.name,host:host,path:"/"+rp.drop(while:{$0 == "/"}),port:sender.port,secure:sender.type.contains("_ipps"),wire:raw ? "RAW 9100" : lpr ? "LPR / LPD" : "IPP / IPPS",suggestedDriver:suggested,advertisedFormats:formats)
        if !results.contains(where:{$0.id == r.id}) { results.append(r) }
        message = "Found \(results.count) advertised services."
    }
}
