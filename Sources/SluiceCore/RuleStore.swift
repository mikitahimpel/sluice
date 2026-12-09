import Foundation

public protocol RuleStore {
    func load() throws -> RuleSet
    func save(_ ruleSet: RuleSet) throws
}

public enum RuleStoreError: Error {
    case malformedConfig(underlying: Error)
    case invalidVersion(Int)
}

extension RuleStoreError: CustomStringConvertible {
    public var description: String {
        switch self {
        case .malformedConfig(let underlying):
            return "rules.json is not valid: \(underlying)"
        case .invalidVersion(let version):
            return "rules.json has version \(version); this Sluice reads version 1."
        }
    }
}

public final class FileSystemRuleStore: RuleStore {
    private let directory: URL
    private let fileName: String

    public init(directory: URL? = nil, fileName: String = "rules.json") throws {
        self.directory = try directory ?? SluiceIdentity.supportDirectory()
        self.fileName = fileName
        try FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true
        )
    }

    public var fileURL: URL {
        directory.appendingPathComponent(fileName)
    }

    public func load() throws -> RuleSet {
        let url = fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            return RuleSet(version: 1, defaultBrowser: "com.apple.Safari", rules: [])
        }
        let data = try Data(contentsOf: url)
        let ruleSet: RuleSet
        do {
            ruleSet = try JSONDecoder().decode(RuleSet.self, from: data)
        } catch {
            throw RuleStoreError.malformedConfig(underlying: error)
        }
        guard ruleSet.version == 1 else {
            throw RuleStoreError.invalidVersion(ruleSet.version)
        }
        return ruleSet
    }

    /// Writes through a symbolic link instead of replacing it, so `rules.json` can be a link
    /// into a dotfiles checkout (fleet's `checkoutLinks`) and edits land in that checkout.
    public func save(_ ruleSet: RuleSet) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(ruleSet)
        let destination = fileURL.resolvingSymlinksInPath()
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(destination.lastPathComponent + ".tmp")
        if FileManager.default.fileExists(atPath: temporary.path) {
            try FileManager.default.removeItem(at: temporary)
        }
        try data.write(to: temporary, options: .atomic)
        _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
    }
}
