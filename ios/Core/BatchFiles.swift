import Foundation

enum BatchFiles {
    static let limit = 32 * 1024 * 1024

    // Enforce the aggregate byte limit during the read, including providers with stale size metadata.
    static func read(_ url: URL, used: Int) throws -> Data {
        guard (0..<limit).contains(used) else { throw PrintError.message("Combined input limit is 32 MB.") }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var result = Data()
        let remaining = limit - used
        while let chunk = try handle.read(upToCount: min(65536, remaining - result.count + 1)), !chunk.isEmpty {
            guard chunk.count <= remaining - result.count else { throw PrintError.message("Combined input limit is 32 MB.") }
            result.append(chunk)
        }
        guard !result.isEmpty else { throw PrintError.message("Empty document.") }
        return result
    }

    // Allow a grace period for share sheets. Only remove private, generated batch directories.
    static func expire(in root: URL, before cutoff: Date) {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]) else { return }
        for child in children {
            let name = child.lastPathComponent
            guard name.hasPrefix("batch-"), UUID(uuidString: String(name.dropFirst(6))) != nil,
                  let meta = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]),
                  meta.isSymbolicLink == false, meta.isDirectory == true,
                  let modified = meta.contentModificationDate, modified < cutoff else { continue }
            try? fm.removeItem(at: child)
        }
    }
}
