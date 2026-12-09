import AppKit
import ArgumentParser
import SluiceCore
import SluiceSystem

@main
struct SluiceCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sluice",
        abstract: "Route links to the right browser.",
        discussion: """
        Sluice is the macOS default browser and forwards each link by rules, first match \
        wins. A rule matches the app the link was clicked in or the link's host. Links \
        no rule matches open in the fallback browser.

        Rules live in ~/Library/Application Support/Sluice/rules.json. Every change made \
        here reaches the running app at once.
        """,
        version: SluiceCore.version,
        subcommands: [
            Status.self,
            Rules.self,
            Fallback.self,
            Browsers.self,
            Apps.self,
            Profiles.self,
            Test.self,
            Open.self,
            Log.self,
            Export.self,
            Import.self,
            MakeDefault.self,
            MenuBar.self,
            Settings.self,
        ]
    )
}

// MARK: - Status

struct Status: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show whether Sluice receives links, the fallback browser and the rules."
    )

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        let workspace = try Workspace.load()
        let ruleSet = try workspace.loadRules()
        let client = DefaultBrowserClient()
        let report = StatusReport(
            isDefaultBrowser: client.isSluiceDefault(),
            systemDefaultBrowser: client.currentDefaultBrowser(),
            appRunning: !NSRunningApplication
                .runningApplications(withBundleIdentifier: SluiceIdentity.bundleID).isEmpty,
            menuBarIcon: SluicePreferences.showsMenuBarIcon,
            fallbackBrowser: ruleSet.defaultBrowser,
            rules: ruleSet.rules.count,
            enabledRules: ruleSet.rules.filter(\.enabled).count,
            rulesFile: workspace.store.fileURL.path
        )
        if json {
            try Output.printJSON(report)
            return
        }
        let receiving = report.isDefaultBrowser
            ? "yes"
            : "no — the system default is \(report.systemDefaultBrowser.map(workspace.browserName) ?? "unset"). Run `sluice make-default`."
        print("Receives links:  \(receiving)")
        print("App running:     \(report.appRunning ? "yes" : "no")")
        print("Menu bar icon:   \(report.menuBarIcon ? "shown" : "hidden")")
        print("Fallback:        \(workspace.browserName(report.fallbackBrowser))")
        print("Rules:           \(report.enabledRules) of \(report.rules) enabled")
        print("Rules file:      \(report.rulesFile)")
    }
}

struct StatusReport: Encodable {
    let isDefaultBrowser: Bool
    let systemDefaultBrowser: String?
    let appRunning: Bool
    let menuBarIcon: Bool
    let fallbackBrowser: String
    let rules: Int
    let enabledRules: Int
    let rulesFile: String
}

// MARK: - Fallback

struct Fallback: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show or set the browser for links no rule matches."
    )

    @Argument(help: "Browser name or bundle id. Omit to show the current one.")
    var browser: String?

    func run() throws {
        let workspace = try Workspace.load()
        var ruleSet = try workspace.loadRules()
        guard let browser else {
            print("\(workspace.browserName(ruleSet.defaultBrowser)) (\(ruleSet.defaultBrowser))")
            return
        }
        let resolved = try AppResolver.resolve(browser, in: workspace.browsers, kind: "browser")
        ruleSet.defaultBrowser = resolved.bundleID
        try workspace.save(ruleSet)
        print("Fallback: \(resolved.displayName) (\(resolved.bundleID))")
    }
}

// MARK: - Catalogs

struct Browsers: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "List installed browsers.")

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        let browsers = BrowserCatalog().installedBrowsers()
        try Output.printApps(browsers, json: json)
    }
}

struct Apps: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List apps that can be a rule's source."
    )

    @Argument(help: "Only apps whose name or bundle id contains this.")
    var filter: String?

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        var apps = AppCatalog().installedApps()
        if let filter {
            apps = apps.filter {
                $0.displayName.localizedCaseInsensitiveContains(filter)
                    || $0.bundleID.localizedCaseInsensitiveContains(filter)
            }
        }
        try Output.printApps(apps, json: json)
    }
}

struct Profiles: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List Google Chrome profiles a rule can open links in."
    )

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        let profiles = ChromeProfileCatalog().profiles()
        if json {
            try Output.printJSON(profiles.map(ProfileJSON.init))
            return
        }
        guard !profiles.isEmpty else {
            print("No Chrome profiles found.")
            return
        }
        let rows = profiles.map { [$0.directory, $0.name, $0.userName ?? ""] }
        Output.printTable(header: ["DIRECTORY", "NAME", "ACCOUNT"], rows: rows)
    }
}

struct ProfileJSON: Encodable {
    let directory: String
    let name: String
    let userName: String?

    init(_ profile: ChromeProfile) {
        directory = profile.directory
        name = profile.name
        userName = profile.userName
    }
}

// MARK: - Test and open

struct Test: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show where a link would open, without opening it."
    )

    @Argument(help: "The link, with its scheme (https://…).") var url: String

    @Option(name: .long, help: "App the click comes from: name or bundle id.")
    var from: String?

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        let workspace = try Workspace.load()
        let ruleSet = try workspace.loadRules()
        let source = try from.map { try AppResolver.resolveSourceApp($0, in: workspace.apps) }
        let preview = try RoutePreviewer
            .preview(urlString: url, sourceBundleID: source, ruleSet: ruleSet)
            .mapError { _ in ValidationError("Not a URL: \(url). Include the scheme, e.g. https://.") }
            .get()
        let position = preview.matchedRule.flatMap { rule in
            ruleSet.rules.firstIndex { $0.id == rule.id }.map { $0 + 1 }
        }
        let result = TestResult(
            url: preview.unwrappedURL.absoluteString,
            unwrappedFrom: preview.didUnwrap ? preview.originalURL.absoluteString : nil,
            source: source,
            target: preview.target,
            targetName: workspace.browserName(preview.target),
            chromeProfile: preview.chromeProfile,
            rulePosition: position,
            ruleID: preview.matchedRule?.id.uuidString
        )
        if json {
            try Output.printJSON(result)
            return
        }
        if let original = result.unwrappedFrom {
            print("Unwrapped \(original)")
            print("       to \(result.url)")
        }
        let reason = position.map { "rule \($0) (\(workspace.describe(preview.matchedRule!.match)))" }
            ?? "the fallback"
        let profile = result.chromeProfile.map { ", profile \($0)" } ?? ""
        print("→ \(result.targetName)\(profile), by \(reason)")
    }
}

struct TestResult: Encodable {
    let url: String
    let unwrappedFrom: String?
    let source: String?
    let target: String
    let targetName: String
    let chromeProfile: String?
    let rulePosition: Int?
    let ruleID: String?
}

struct Open: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Open a link the way Sluice would route it, or in a browser you name."
    )

    @Argument(help: "The link, with its scheme.") var url: String

    @Option(name: .long, help: "Route as if clicked in this app: name or bundle id.")
    var from: String?

    @Option(name: .long, help: "Skip the rules and open in this browser.")
    var `in`: String?

    func run() throws {
        let workspace = try Workspace.load()
        let ruleSet = try workspace.loadRules()
        guard let link = URL(string: url), link.scheme != nil else {
            throw ValidationError("Not a URL: \(url). Include the scheme, e.g. https://.")
        }
        let unwrapped = LinkUnwrapper.unwrap(link)
        let source = try from.map { try AppResolver.resolveSourceApp($0, in: workspace.apps) }
        let decision: RouteDecision
        if let browser = `in` {
            let resolved = try AppResolver.resolve(browser, in: workspace.browsers, kind: "browser")
            decision = RouteDecision(target: resolved.bundleID)
        } else {
            let request = RouteRequest(url: unwrapped, sourceBundleID: source)
            decision = RuleEngine.decide(request, against: ruleSet)
        }
        try OpenAndWait.open(unwrapped, with: decision.target, chromeProfile: decision.chromeProfile)
        print("Opened in \(workspace.browserName(decision.target))")
    }
}

// MARK: - Log

struct Log: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Show the links Sluice routed most recently, newest first."
    )

    @Option(name: [.customShort("n"), .long], help: "How many.") var count = 20

    @Flag(help: "Print JSON.") var json = false

    func run() throws {
        let workspace = try Workspace.load()
        let events = try RouteHistoryFile().recent(limit: count)
        if json {
            try Output.printJSON(events)
            return
        }
        guard !events.isEmpty else {
            print("No routed links yet.")
            return
        }
        let ruleSet = try workspace.loadRules()
        let rows = events.map { event in
            [
                Output.timeFormatter.string(from: event.timestamp),
                event.sourceBundleID.map(workspace.appName) ?? "—",
                workspace.browserName(event.target),
                event.matchedRuleID.flatMap { id in
                    ruleSet.rules.firstIndex { $0.id == id }.map { "rule \($0 + 1)" }
                } ?? "fallback",
                Output.truncate(event.url.absoluteString, to: 60),
            ]
        }
        Output.printTable(header: ["TIME", "FROM", "OPENED IN", "BY", "URL"], rows: rows)
    }
}

// MARK: - Import and export

struct Export: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Print the rules as JSON.")

    @Option(name: .shortAndLong, help: "Write to this file instead of stdout.")
    var output: String?

    func run() throws {
        let ruleSet = try Workspace.load().loadRules()
        let data = try Output.encoder.encode(ruleSet)
        guard let output else {
            print(String(decoding: data, as: UTF8.self))
            return
        }
        try data.write(to: URL(fileURLWithPath: output), options: .atomic)
        print("Wrote \(ruleSet.rules.count) rules to \(output)")
    }
}

struct Import: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Load rules from JSON: a full export, {\"rules\": [...]} or a bare array.",
        discussion: "Rules without an id get one. Pass - to read stdin."
    )

    @Argument(help: "JSON file, or - for stdin.") var path: String

    @Flag(help: "Add the rules after the current ones.") var append = false
    @Flag(help: "Replace all current rules and the fallback.") var replace = false

    func validate() throws {
        guard append != replace else {
            throw ValidationError("Pass exactly one of --append or --replace.")
        }
    }

    func run() throws {
        let workspace = try Workspace.load()
        var ruleSet = try workspace.loadRules()
        let text = try readInput()
        let incoming = try RuleSetDecoder.decode(text, fallbackDefault: ruleSet.defaultBrowser)
        if replace {
            ruleSet = incoming
        } else {
            ruleSet.rules.append(contentsOf: incoming.rules)
        }
        try workspace.save(ruleSet)
        let verb = replace ? "Replaced rules with" : "Added"
        let noun = incoming.rules.count == 1 ? "rule" : "rules"
        print("\(verb) \(incoming.rules.count) \(noun). Now \(ruleSet.rules.count) in total.")
    }

    private func readInput() throws -> String {
        guard path != "-" else {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            return String(decoding: data, as: UTF8.self)
        }
        return try String(contentsOfFile: path, encoding: .utf8)
    }
}

// MARK: - System

struct MakeDefault: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "make-default",
        abstract: "Make Sluice the macOS default browser. macOS asks you to confirm."
    )

    func run() throws {
        let client = DefaultBrowserClient()
        guard !client.isSluiceDefault() else {
            print("Sluice already receives links.")
            return
        }
        guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: SluiceIdentity.bundleID) != nil else {
            throw ValidationError("Sluice.app isn't installed.")
        }
        client.requestBecomeDefault()
        print("Confirm \"Use Sluice\" in the dialog macOS shows. Check with `sluice status`.")
    }
}

struct MenuBar: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "menubar",
        abstract: "Show or hide the menu bar icon.",
        discussion: "With the icon hidden, open the settings with `sluice settings` or by launching Sluice again."
    )

    enum Visibility: String, ExpressibleByArgument, CaseIterable {
        case show, hide
    }

    @Argument(help: "show or hide. Omit to print the current state.")
    var visibility: Visibility?

    func run() throws {
        guard let visibility else {
            print(SluicePreferences.showsMenuBarIcon ? "shown" : "hidden")
            return
        }
        SluicePreferences.showsMenuBarIcon = visibility == .show
        SluiceIdentity.postConfigDidChange()
        print("Menu bar icon \(visibility == .show ? "shown" : "hidden").")
    }
}

struct Settings: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Open the Sluice window.")

    func run() throws {
        let url = URL(string: "\(SluiceIdentity.urlScheme)://settings")!
        guard NSWorkspace.shared.open(url) else {
            throw ValidationError("Couldn't open Sluice. Is Sluice.app installed?")
        }
    }
}
