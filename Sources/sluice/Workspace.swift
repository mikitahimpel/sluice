import AppKit
import SluiceCore
import SluiceSystem

/// What every command reads: the rule file, the installed browsers and apps, and the
/// way to tell a running Sluice that the rules changed.
struct Workspace {
    let store: FileSystemRuleStore
    let browsers: [AppInfo]
    let apps: [AppInfo]

    static func load() throws -> Workspace {
        Workspace(
            store: try FileSystemRuleStore(),
            browsers: BrowserCatalog().installedBrowsers(),
            apps: AppCatalog().installedApps()
        )
    }

    func loadRules() throws -> RuleSet {
        try store.load()
    }

    /// Saves and tells the app to reload, so the settings window shows the change.
    func save(_ ruleSet: RuleSet) throws {
        try store.save(ruleSet)
        SluiceIdentity.postConfigDidChange()
    }

    func browserName(_ bundleID: String) -> String {
        browsers.first { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }?
            .displayName ?? bundleID
    }

    func appName(_ bundleID: String) -> String {
        if let app = apps.first(where: { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }) {
            return app.displayName
        }
        return AppResolver.nameFromLaunchServices(bundleID) ?? bundleID
    }

    func describe(_ match: Match) -> String {
        switch match {
        case .sourceApp(let bundleID):
            return "from \(appName(bundleID))"
        case .urlHost(let glob):
            return "host \(glob)"
        }
    }
}
