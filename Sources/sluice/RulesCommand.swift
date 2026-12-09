import ArgumentParser
import Foundation
import SluiceCore
import SluiceSystem

struct Rules: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List and change routing rules. The first enabled rule that matches wins.",
        discussion: "Name a rule by its position in `sluice rules list` or by the start of its id.",
        subcommands: [List.self, Add.self, Remove.self, Enable.self, Disable.self, Move.self],
        defaultSubcommand: List.self
    )
}

extension Rules {
    struct List: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "List rules in the order they run.")

        @Flag(help: "Print JSON.") var json = false

        func run() throws {
            let workspace = try Workspace.load()
            let ruleSet = try workspace.loadRules()
            let listed = ruleSet.rules.enumerated().map { offset, rule in
                ListedRule(position: offset + 1, rule: rule, workspace: workspace)
            }
            if json {
                try Output.printJSON(ListedRuleSet(
                    fallbackBrowser: ruleSet.defaultBrowser,
                    fallbackBrowserName: workspace.browserName(ruleSet.defaultBrowser),
                    rules: listed
                ))
                return
            }
            if listed.isEmpty {
                print("No rules. Every link opens in \(workspace.browserName(ruleSet.defaultBrowser)).")
                print("Add one: sluice rules add --host '*.figma.com' --open Figma")
                return
            }
            let rows = listed.map { rule in
                [
                    "\(rule.position)",
                    rule.enabled ? "on" : "off",
                    rule.matchDescription,
                    rule.targetName + (rule.chromeProfile.map { " (\($0))" } ?? ""),
                    String(rule.id.prefix(8)),
                ]
            }
            Output.printTable(header: ["#", "", "WHEN", "OPEN IN", "ID"], rows: rows)
            print("Otherwise: \(workspace.browserName(ruleSet.defaultBrowser))")
        }
    }

    struct Add: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Add a rule.",
            discussion: """
            Examples:
              sluice rules add --from Slack --open Chrome --profile "Profile 1"
              sluice rules add --host '*.figma.com' --open Figma --at 1
            Host patterns use * for any run of characters and ? for one.
            """
        )

        @Option(name: .long, help: "Match links clicked in this app: name or bundle id.")
        var from: String?

        @Option(name: .long, help: "Match links whose host fits this pattern, e.g. '*.github.com'.")
        var host: String?

        @Option(name: .long, help: "Browser to open matching links in: name or bundle id.")
        var open: String

        @Option(name: .long, help: "Chrome profile directory, from `sluice profiles`.")
        var profile: String?

        @Option(name: .long, help: "Position to insert at (1 runs first). Default: last.")
        var at: Int?

        @Flag(help: "Add the rule switched off.") var disabled = false

        func validate() throws {
            guard (from == nil) != (host == nil) else {
                throw ValidationError("Pass exactly one of --from or --host.")
            }
        }

        func run() throws {
            let workspace = try Workspace.load()
            var ruleSet = try workspace.loadRules()
            let match: Match
            if let from {
                match = .sourceApp(bundleID: try AppResolver.resolveSourceApp(from, in: workspace.apps))
            } else {
                match = .urlHost(glob: host!.trimmingCharacters(in: .whitespaces).lowercased())
            }
            let browser = try AppResolver.resolve(open, in: workspace.browsers, kind: "browser")
            let rule = Rule(
                enabled: !disabled,
                match: match,
                target: browser.bundleID,
                chromeProfile: profile
            )
            try ruleSet.insertRule(rule, atPosition: at)
            try workspace.save(ruleSet)
            let position = (ruleSet.rules.firstIndex { $0.id == rule.id } ?? 0) + 1
            print("Added rule \(position): \(workspace.describe(match)) → \(browser.displayName)")
        }
    }

    struct Remove: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Delete a rule.")

        @Argument(help: "Position or id prefix.") var rule: String

        func run() throws {
            let workspace = try Workspace.load()
            var ruleSet = try workspace.loadRules()
            let removed = ruleSet.rules[try ruleSet.indexOfRule(rule)]
            ruleSet.removeRule(id: removed.id)
            try workspace.save(ruleSet)
            print("Removed: \(workspace.describe(removed.match)) → \(workspace.browserName(removed.target))")
        }
    }

    struct Enable: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Switch a rule on.")

        @Argument(help: "Position or id prefix.") var rule: String

        func run() throws {
            try setEnabled(true, reference: rule)
        }
    }

    struct Disable: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Switch a rule off without deleting it.")

        @Argument(help: "Position or id prefix.") var rule: String

        func run() throws {
            try setEnabled(false, reference: rule)
        }
    }

    struct Move: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Move a rule to another position.")

        @Argument(help: "Position or id prefix.") var rule: String

        @Option(name: .long, help: "New position, 1 runs first.") var to: Int

        func run() throws {
            let workspace = try Workspace.load()
            var ruleSet = try workspace.loadRules()
            let moving = ruleSet.rules[try ruleSet.indexOfRule(rule)]
            try ruleSet.moveRule(id: moving.id, toPosition: to)
            try workspace.save(ruleSet)
            print("Moved \(workspace.describe(moving.match)) to position \(to).")
        }
    }
}

private func setEnabled(_ enabled: Bool, reference: String) throws {
    let workspace = try Workspace.load()
    var ruleSet = try workspace.loadRules()
    let rule = ruleSet.rules[try ruleSet.indexOfRule(reference)]
    ruleSet.setRule(id: rule.id, enabled: enabled)
    try workspace.save(ruleSet)
    print("\(enabled ? "Enabled" : "Disabled"): \(workspace.describe(rule.match))")
}

struct ListedRuleSet: Encodable {
    let fallbackBrowser: String
    let fallbackBrowserName: String
    let rules: [ListedRule]
}

struct ListedRule: Encodable {
    let position: Int
    let id: String
    let enabled: Bool
    let matchType: String
    let matchValue: String
    let matchDescription: String
    let target: String
    let targetName: String
    let chromeProfile: String?

    init(position: Int, rule: Rule, workspace: Workspace) {
        self.position = position
        id = rule.id.uuidString
        enabled = rule.enabled
        switch rule.match {
        case .sourceApp(let bundleID):
            matchType = "sourceApp"
            matchValue = bundleID
        case .urlHost(let glob):
            matchType = "urlHost"
            matchValue = glob
        }
        matchDescription = workspace.describe(rule.match)
        target = rule.target
        targetName = workspace.browserName(rule.target)
        chromeProfile = rule.chromeProfile
    }
}
