import AppKit
import SluiceSystem

enum ResolveError: Error, CustomStringConvertible {
    case notFound(kind: String, query: String, hint: String)
    case ambiguous(kind: String, query: String, candidates: [AppInfo])

    var description: String {
        switch self {
        case .notFound(let kind, let query, let hint):
            return "No \(kind) matches \"\(query)\". \(hint)"
        case .ambiguous(let kind, let query, let candidates):
            let list = candidates.prefix(8)
                .map { "  \($0.displayName) (\($0.bundleID))" }
                .joined(separator: "\n")
            return "\"\(query)\" matches several \(kind)s:\n\(list)\nPass the bundle id."
        }
    }
}

/// Turns what a person types ("chrome", "Google Chrome", "com.google.Chrome") into a
/// bundle id. Exact bundle id wins, then exact name, then a single partial match.
enum AppResolver {
    static func resolve(_ query: String, in candidates: [AppInfo], kind: String) throws -> AppInfo {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if let byID = candidates.first(where: { equal($0.bundleID, trimmed) }) {
            return byID
        }
        let byName = candidates.filter { equal($0.displayName, trimmed) }
        if byName.count == 1 {
            return byName[0]
        }
        let partial = candidates.filter {
            $0.displayName.localizedCaseInsensitiveContains(trimmed)
                || $0.bundleID.localizedCaseInsensitiveContains(trimmed)
        }
        if partial.count == 1 {
            return partial[0]
        }
        if partial.count > 1 {
            throw ResolveError.ambiguous(kind: kind, query: trimmed, candidates: partial)
        }
        throw ResolveError.notFound(
            kind: kind,
            query: trimmed,
            hint: "List them with `sluice \(kind == "browser" ? "browsers" : "apps")`."
        )
    }

    /// Source apps may live outside the folders `AppCatalog` scans, so a bundle id that
    /// Launch Services knows is accepted as is.
    static func resolveSourceApp(_ query: String, in apps: [AppInfo]) throws -> String {
        do {
            return try resolve(query, in: apps, kind: "app").bundleID
        } catch ResolveError.notFound(let kind, let missing, let hint) {
            guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: query) != nil else {
                throw ResolveError.notFound(kind: kind, query: missing, hint: hint)
            }
            return query
        }
    }

    static func nameFromLaunchServices(_ bundleID: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        return FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")
    }

    private static func equal(_ lhs: String, _ rhs: String) -> Bool {
        lhs.caseInsensitiveCompare(rhs) == .orderedSame
    }
}
