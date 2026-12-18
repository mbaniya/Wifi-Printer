import Foundation
import SwiftUI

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
    private var browsers: [NetServiceBrowser] = []
    private var services: [NetService] = []
    func start() {
        stop(); results = []; message = "Searching for advertised printers…"
        for type in ["_ipp._tcp.","_ipps._tcp.","_printer._tcp.","_pdl-datastream._tcp."] {
            let b = NetServiceBrowser(); b.delegate = self; browsers.append(b); b.searchForServices(ofType:type,inDomain:"local.")
        }
    }
    func stop() { browsers.forEach { $0.stop() }; services.forEach { $0.stop() }; browsers = []; services = [] }
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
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
