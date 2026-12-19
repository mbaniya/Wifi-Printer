import Foundation

enum RouterDiscovery {
    // Only offer private IPv4 gateways reported by the current Wi-Fi path.
    // Authentication and plaintext approval for printing remain separate.
    static func isPrivateGateway(_ host: String) -> Bool {
        let parts = host.split(separator: ".", omittingEmptySubsequences:false)
        let bytes = parts.compactMap { UInt8($0) }
        guard bytes.count == 4, bytes.map({String($0)}).joined(separator:".") == host else { return false }
        return bytes[0] == 10 || (bytes[0] == 172 && (16...31).contains(bytes[1])) ||
            (bytes[0] == 192 && bytes[1] == 168)
    }
    static func query(host: String, consent: Bool) throws -> PrinterConfiguration {
        guard consent, isPrivateGateway(host) else {
            throw PrintError.message("Choose a private Wi-Fi router and approve the unencrypted lookup.")
        }
        return try PrinterConfiguration(host: host, port: 631, path: "/", transport: .ipp,
            auth: .none, username: "", password: "", allowPlain: consent,
            fingerprint: "", format: .octet).validated()
    }

    static func paths(_ uris: [String]) -> [String] {
        // Some routers advertise their own hostname or localhost. Use only the
        // queue path and keep the endpoint on the user-selected gateway.
        var routes = Set<String>()
        for uri in uris {
            guard let u = URLComponents(string: uri),
                  ["ipp","http"].contains(u.scheme?.lowercased() ?? ""),
                  u.host?.isEmpty == false, u.user == nil, u.password == nil,
                  u.query == nil, u.fragment == nil else { continue }
            let p = u.path
            guard p.hasPrefix("/"), p.count > 1, p.utf8.count <= 500,
                  !p.contains("//"), !p.contains(".."), !p.contains("/./"),
                  p.rangeOfCharacter(from: .controlCharacters) == nil,
                  !p.contains("?"), !p.contains("#"), !p.contains("%") else { continue }
            routes.insert(p)
        }
        return routes.sorted()
    }
}
