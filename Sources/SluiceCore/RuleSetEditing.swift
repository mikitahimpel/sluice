import Foundation

public enum RuleSetEditError: Error, Equatable, CustomStringConvertible {
    case ruleNotFound(String)
    case ambiguousRule(String)
    case indexOutOfRange(Int, count: Int)

    public var description: String {
        switch self {
        case .ruleNotFound(let reference):
            return "No rule matches \"\(reference)\"."
        case .ambiguousRule(let reference):
            return "\"\(reference)\" matches more than one rule id. Use more characters."
        case .indexOutOfRange(let index, let count):
            return "Position \(index) is outside 1...\(count)."
        }
    }
}

/// Rule edits shared by the settings window and the CLI. Positions are 1-based, as the
/// CLI prints them.
extension RuleSet {
    /// Finds a rule by 1-based position or by a prefix of its id.
    public func indexOfRule(_ reference: String) throws -> Int {
        if let position = Int(reference) {
            guard position >= 1, position <= rules.count else {
                throw RuleSetEditError.indexOutOfRange(position, count: rules.count)
            }
            return position - 1
        }
        let prefix = reference.lowercased()
        let hits = rules.indices.filter { rules[$0].id.uuidString.lowercased().hasPrefix(prefix) }
        guard let first = hits.first else { throw RuleSetEditError.ruleNotFound(reference) }
        guard hits.count == 1 else { throw RuleSetEditError.ambiguousRule(reference) }
        return first
    }

    public mutating func insertRule(_ rule: Rule, atPosition position: Int? = nil) throws {
        guard let position else {
            rules.append(rule)
            return
        }
        guard position >= 1, position <= rules.count + 1 else {
            throw RuleSetEditError.indexOutOfRange(position, count: rules.count + 1)
        }
        rules.insert(rule, at: position - 1)
    }

    public mutating func replaceRule(_ rule: Rule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else {
            rules.append(rule)
            return
        }
        rules[index] = rule
    }

    public mutating func removeRule(id: Rule.ID) {
        rules.removeAll { $0.id == id }
    }

    public mutating func setRule(id: Rule.ID, enabled: Bool) {
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        rules[index].enabled = enabled
    }

    public mutating func moveRule(id: Rule.ID, toPosition position: Int) throws {
        guard let from = rules.firstIndex(where: { $0.id == id }) else {
            throw RuleSetEditError.ruleNotFound(id.uuidString)
        }
        guard position >= 1, position <= rules.count else {
            throw RuleSetEditError.indexOutOfRange(position, count: rules.count)
        }
        let rule = rules.remove(at: from)
        rules.insert(rule, at: position - 1)
    }

    public mutating func moveRules(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { rules[$0] }
        let insertionPoint = destination - source.filter { $0 < destination }.count
        for index in source.sorted(by: >) {
            rules.remove(at: index)
        }
        rules.insert(contentsOf: moving, at: insertionPoint)
    }
}
