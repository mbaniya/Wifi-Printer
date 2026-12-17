import Foundation
import Security
import SwiftUI

struct SavedPrinter: Codable, Identifiable {
    var id: UUID
    var paper: Paper?
    var resolution: Int?
    var name, host, port, path, transport, auth, username, fingerprint, format, driver, wire: String
}
struct PrintRecord: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var name: String
    var pages: Int
    var status: String
    var printer: String?
    var selection: [Int]?
    var copies: Int?
    var test: Bool?
}
enum LocalStore {
    static func read<T: Decodable>(_ key: String, fallback: T) -> T {
        guard let bytes = UserDefaults.standard.data(forKey:key), let result = try? JSONDecoder().decode(T.self,from:bytes) else { return fallback }
        return result
    }
    static func write<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data,forKey:key) }
    }
    static func query(_ id: String) -> [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"WiFiPrinter",kSecAttrAccount as String:id]
    }
    static func removePassword(_ id: String) { SecItemDelete(query(id) as CFDictionary) }
    static func password(_ id: String) -> String? {
        var q = query(id); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&result) == errSecSuccess, let bytes = result as? Data else { return nil }
        return String(data:bytes,encoding:.utf8)
    }
    static func savePassword(_ password: String, _ id: String) throws {
        removePassword(id)
        var q = query(id); q[kSecValueData as String] = Data(password.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(q as CFDictionary,nil) == errSecSuccess else { throw PrintError.message("Could not save password in Keychain.") }
    }
}
struct RasterPreview: View {
    let data: Data
    let page: Int
    let sheet: Sheet
    var body: some View {
        if let image = Raster.thumbnail(data,page:page,sheet:sheet) {
            Image(uiImage:image).resizable().scaledToFit().padding().background(Color.gray.opacity(0.15))
        } else { Text("Preview unavailable") }
    }
}
