import XCTest
@testable import SluiceCore

final class RouteHistoryFileTests: XCTestCase {
    func testRecentReturnsNewestFirst() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = RouteHistoryFile(fileURL: directory.appendingPathComponent("routes.jsonl"))

        for second in 0..<3 {
            file.append(RouteEvent(
                timestamp: Date(timeIntervalSince1970: TimeInterval(second)),
                url: URL(string: "https://example.com/\(second)")!,
                sourceBundleID: nil,
                target: "com.apple.Safari",
                matchedRuleID: nil
            ))
        }

        let recent = file.recent(limit: 2)
        XCTAssertEqual(recent.map(\.url.lastPathComponent), ["2", "1"])
    }
}
