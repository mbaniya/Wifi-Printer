import Foundation
import XCTest
@testable import PrintCore

final class BatchFilesTests: XCTestCase {
    func testBoundedReadAndCleanup() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let file = root.appendingPathComponent("original")
        let data = Data(repeating: 7, count: 65537)
        try data.write(to: file)
        let used = BatchFiles.limit - data.count
        XCTAssertEqual(try BatchFiles.read(file, used: used), data)
        XCTAssertThrowsError(try BatchFiles.read(file, used: used + 1))
        XCTAssertThrowsError(try BatchFiles.read(file, used: -1))
        let empty = root.appendingPathComponent("empty")
        try Data().write(to: empty)
        XCTAssertThrowsError(try BatchFiles.read(empty, used: 0))
        let old = root.appendingPathComponent("batch-" + UUID().uuidString)
        let fresh = root.appendingPathComponent("batch-" + UUID().uuidString)
        let other = root.appendingPathComponent("batch-unrelated")
        for folder in [old, fresh, other] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        for folder in [old, other] { try fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: 100)], ofItemAtPath: folder.path) }
        BatchFiles.expire(in: root, before: Date(timeIntervalSince1970: 200))
        XCTAssertFalse(fm.fileExists(atPath: old.path))
        XCTAssertTrue(fm.fileExists(atPath: fresh.path))
        XCTAssertTrue(fm.fileExists(atPath: other.path))
        XCTAssertEqual(try Data(contentsOf: file), data)
    }
}
