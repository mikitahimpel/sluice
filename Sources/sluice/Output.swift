import Foundation
import SluiceSystem

enum Output {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d HH:mm:ss"
        return formatter
    }()

    static func printJSON<Value: Encodable>(_ value: Value) throws {
        print(String(decoding: try encoder.encode(value), as: UTF8.self))
    }

    static func printApps(_ apps: [AppInfo], json: Bool) throws {
        if json {
            try printJSON(apps.map { AppJSON(bundleID: $0.bundleID, name: $0.displayName) })
            return
        }
        guard !apps.isEmpty else {
            print("None found.")
            return
        }
        printTable(header: ["NAME", "BUNDLE ID"], rows: apps.map { [$0.displayName, $0.bundleID] })
    }

    /// Left-aligned columns, two spaces apart. The last column is never padded.
    static func printTable(header: [String], rows: [[String]]) {
        let all = [header] + rows
        let widths = header.indices.map { column in
            all.map { $0[column].count }.max() ?? 0
        }
        for row in all {
            let cells = row.enumerated().map { column, cell in
                column == row.count - 1 ? cell : cell.padding(toLength: widths[column], withPad: " ", startingAt: 0)
            }
            print(cells.joined(separator: "  "))
        }
    }

    static func truncate(_ text: String, to limit: Int) -> String {
        guard text.count > limit else { return text }
        return String(text.prefix(limit - 1)) + "…"
    }
}

struct AppJSON: Encodable {
    let bundleID: String
    let name: String
}
