import Foundation

public enum RuleSetDecodeError: Error, Equatable, CustomStringConvertible {
    case notJSON
    case unsupportedShape
    case invalidVersion(Int)
    case message(String)

    public var description: String {
        switch self {
        case .notJSON: return "That doesn't look like JSON."
        case .unsupportedShape: return "The JSON doesn't contain a rules array."
        case .invalidVersion(let version): return "Unsupported version \(version). Expected 1."
        case .message(let message): return message
        }
    }
}

/// Reads rules written by a person or a chatbot: a full `RuleSet`, `{ "rules": [...] }`,
/// or a bare array of rules, optionally inside a ```json fence. Rules without an `id`
/// or `enabled` get a fresh id and start enabled.
public enum RuleSetDecoder {
    public static func decode(_ raw: String, fallbackDefault: String) throws -> RuleSet {
        let cleaned = stripCodeFence(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let data = cleaned.data(using: .utf8) else { throw RuleSetDecodeError.notJSON }
        let decoder = JSONDecoder()

        if let full = try? decoder.decode(LenientRuleSet.self, from: data) {
            let version = full.version ?? 1
            guard version == 1 else { throw RuleSetDecodeError.invalidVersion(version) }
            return RuleSet(
                version: 1,
                defaultBrowser: full.defaultBrowser ?? fallbackDefault,
                rules: full.rules.map(\.rule)
            )
        }
        if let bare = try? decoder.decode([LenientRule].self, from: data) {
            return RuleSet(version: 1, defaultBrowser: fallbackDefault, rules: bare.map(\.rule))
        }
        throw describeFailure(of: data, using: decoder)
    }

    private static func describeFailure(of data: Data, using decoder: JSONDecoder) -> Error {
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            return RuleSetDecodeError.notJSON
        }
        do {
            if json is [Any] {
                _ = try decoder.decode([LenientRule].self, from: data)
            } else {
                _ = try decoder.decode(LenientRuleSet.self, from: data)
            }
        } catch let error as DecodingError {
            return RuleSetDecodeError.message(humanize(error))
        } catch {
            return RuleSetDecodeError.unsupportedShape
        }
        return RuleSetDecodeError.unsupportedShape
    }

    static func stripCodeFence(_ text: String) -> String {
        var body = text
        if body.hasPrefix("```"), let firstNewline = body.firstIndex(of: "\n") {
            body = String(body[body.index(after: firstNewline)...])
        }
        if body.hasSuffix("```") {
            body = String(body.dropLast(3))
        }
        return body.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func humanize(_ error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, let context):
            return "Missing field \"\(key.stringValue)\" at \(path(context))"
        case .typeMismatch(_, let context):
            return "Wrong type at \(path(context))"
        case .valueNotFound(_, let context):
            return "Missing value at \(path(context))"
        case .dataCorrupted(let context):
            return context.debugDescription
        @unknown default:
            return "Could not decode."
        }
    }

    private static func path(_ context: DecodingError.Context) -> String {
        let keys = context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }
        return keys.isEmpty ? "the top level" : keys.joined(separator: ".")
    }

    private struct LenientRuleSet: Decodable {
        let version: Int?
        let defaultBrowser: String?
        let rules: [LenientRule]
    }

    private struct LenientRule: Decodable {
        let id: UUID?
        let enabled: Bool?
        let match: Match
        let target: String
        let chromeProfile: String?

        var rule: Rule {
            Rule(
                id: id ?? UUID(),
                enabled: enabled ?? true,
                match: match,
                target: target,
                chromeProfile: chromeProfile
            )
        }
    }
}
