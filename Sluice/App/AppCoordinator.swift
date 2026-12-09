import AppKit
import Observation
import ServiceManagement
import SluiceCore
import SluiceSystem

@MainActor
@Observable
public final class AppCoordinator {
    public private(set) var ruleSet: RuleSet
    public private(set) var installedBrowsers: [AppInfo] = []
    public private(set) var installedApps: [AppInfo] = []
    public private(set) var chromeProfiles: [ChromeProfile] = []
    public private(set) var isSluiceDefault = false
    public private(set) var recentRoutes: [RouteEvent] = []
    public private(set) var lastError: String?
    public private(set) var showsMenuBarIcon: Bool
    public private(set) var opensAtLogin = false
    var page = MainPage.rules
    /// True while a sheet covers the window; toolbar buttons are off until it closes.
    var presentsSheet = false

    @ObservationIgnored public let routeLog: RouteLog
    @ObservationIgnored public let defaultBrowserClient: DefaultBrowserClient
    @ObservationIgnored let browserResolver: BrowserDisplayNameResolver
    @ObservationIgnored var activeOverridePicker: OverridePickerWindowController?

    @ObservationIgnored private let browserCatalog: BrowserCatalog
    @ObservationIgnored private let appCatalog: AppCatalog
    @ObservationIgnored private let chromeProfileCatalog: ChromeProfileCatalog
    @ObservationIgnored private let ruleStore: RuleStore
    @ObservationIgnored private let history: RouteHistoryFile?
    @ObservationIgnored private let preferences: UserDefaults
    @ObservationIgnored private let router: Router
    @ObservationIgnored private let sourceDetector: SourceDetecting
    @ObservationIgnored private let opener: URLOpening
    // Router's escaping closure reads the latest RuleSet through this box instead of
    // capturing `self`, which avoids a retain cycle and init-order issues.
    @ObservationIgnored private let ruleSetBox: RuleSetBox
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// Routes shown in the Activity page and the menu.
    private static let recentRouteLimit = 100

    public init(
        ruleStore: RuleStore,
        sourceDetector: SourceDetecting,
        opener: URLOpening,
        browserCatalog: BrowserCatalog = BrowserCatalog(),
        appCatalog: AppCatalog = AppCatalog(),
        defaultBrowserClient: DefaultBrowserClient = DefaultBrowserClient(),
        chromeProfileCatalog: ChromeProfileCatalog = ChromeProfileCatalog(),
        history: RouteHistoryFile? = nil,
        preferences: UserDefaults = .standard
    ) {
        self.ruleStore = ruleStore
        self.sourceDetector = sourceDetector
        self.opener = opener
        self.browserCatalog = browserCatalog
        self.appCatalog = appCatalog
        self.defaultBrowserClient = defaultBrowserClient
        self.chromeProfileCatalog = chromeProfileCatalog
        self.history = history
        self.preferences = preferences
        self.routeLog = RouteLog(history: history)
        self.browserResolver = BrowserDisplayNameResolver(catalog: browserCatalog)

        let loaded = Self.loadRuleSet(from: ruleStore)
        let box = RuleSetBox(value: loaded)
        self.ruleSetBox = box
        self.ruleSet = loaded
        self.router = Router(
            ruleSetProvider: { box.value },
            sourceDetector: sourceDetector,
            opener: opener,
            log: routeLog
        )

        SluicePreferences.registerDefaults(in: preferences)
        self.showsMenuBarIcon = preferences.bool(forKey: SluicePreferences.showsMenuBarIconKey)
        refreshCatalogs()
        refreshSystemState()
        refreshRecentRoutes()
        subscribeToOutsideChanges()
    }

    private static func loadRuleSet(from store: RuleStore) -> RuleSet {
        do {
            return try store.load()
        } catch {
            NSLog("AppCoordinator: failed to load RuleSet, using default: %@", String(describing: error))
            return RuleSet(version: 1, defaultBrowser: BundleID.safari, rules: [])
        }
    }

    // MARK: Outside changes

    /// The CLI posts `configDidChange` after writing; Launch Services posts when the
    /// default browser changes; app activation covers anything else, like a hand edit.
    private func subscribeToOutsideChanges() {
        let distributed = DistributedNotificationCenter.default()
        observers.append(distributed.addObserver(
            forName: SluiceIdentity.configDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reloadFromDisk() }
        })
        observers.append(distributed.addObserver(
            forName: Notification.Name("com.apple.LaunchServices.databaseChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshSystemState() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reloadFromDisk() }
        })
    }

    func reloadFromDisk() {
        reloadRuleSet()
        refreshSystemState()
        refreshRecentRoutes()
        let stored = preferences.bool(forKey: SluicePreferences.showsMenuBarIconKey)
        if stored != showsMenuBarIcon {
            showsMenuBarIcon = stored
        }
    }

    func refreshCatalogs() {
        installedBrowsers = browserCatalog.installedBrowsers()
        installedApps = appCatalog.installedApps()
        chromeProfiles = chromeProfileCatalog.profiles()
        browserResolver.invalidate()
    }

    private func refreshSystemState() {
        let isDefault = defaultBrowserClient.isSluiceDefault()
        if isDefault != isSluiceDefault {
            isSluiceDefault = isDefault
        }
        let loginEnabled = SMAppService.mainApp.status == .enabled
        if loginEnabled != opensAtLogin {
            opensAtLogin = loginEnabled
        }
    }

    private func refreshRecentRoutes() {
        guard let history else {
            recentRoutes = routeLog.recent()
            return
        }
        recentRoutes = history.recent(limit: Self.recentRouteLimit)
    }

    // MARK: Routing

    public func handle(urls: [URL]) {
        let unwrapped = urls.map { LinkUnwrapper.unwrap($0) }
        do {
            try router.route(unwrapped)
        } catch {
            NSLog("AppCoordinator: routing failed: %@", String(describing: error))
        }
        refreshRecentRoutes()
    }

    public func handleWithOverride(urls: [URL]) {
        let unwrapped = urls.map { LinkUnwrapper.unwrap($0) }
        guard !unwrapped.isEmpty else { return }
        let source = sourceDetector.currentSourceApp()
        let controller = OverridePickerWindowController(
            urls: unwrapped,
            browsers: browserCatalog.installedBrowsers(),
            onPick: { [weak self] bundleID in
                self?.openOverride(unwrapped, in: bundleID, source: source)
            },
            onCancel: { [weak self] in
                self?.activeOverridePicker = nil
            }
        )
        activeOverridePicker = controller
        controller.present()
    }

    private func openOverride(_ urls: [URL], in bundleID: String, source: String?) {
        do {
            try opener.open(urls, with: bundleID, chromeProfile: nil)
        } catch {
            NSLog("AppCoordinator: override open failed: %@", String(describing: error))
        }
        let now = Date()
        for url in urls {
            routeLog.append(RouteEvent(
                timestamp: now,
                url: url,
                sourceBundleID: source,
                target: bundleID,
                matchedRuleID: nil
            ))
        }
        activeOverridePicker = nil
        refreshRecentRoutes()
    }

    // MARK: Rules

    public func updateRuleSet(_ newRuleSet: RuleSet) {
        // Save before assigning so memory and disk can't diverge. If save throws, the
        // UI keeps showing what's actually on disk.
        do {
            try ruleStore.save(newRuleSet)
        } catch {
            NSLog("AppCoordinator: failed to save RuleSet: %@", String(describing: error))
            lastError = "Couldn't save rules: \(error.localizedDescription)"
            return
        }
        lastError = nil
        assign(newRuleSet)
    }

    /// Applies one edit to the current rules and saves the result.
    func editRules(_ edit: (inout RuleSet) throws -> Void) {
        var updated = ruleSet
        do {
            try edit(&updated)
        } catch {
            lastError = String(describing: error)
            return
        }
        updateRuleSet(updated)
    }

    public func reloadRuleSet() {
        do {
            let loaded = try ruleStore.load()
            if loaded != ruleSet {
                assign(loaded)
            }
        } catch {
            NSLog("AppCoordinator: failed to reload RuleSet: %@", String(describing: error))
        }
    }

    private func assign(_ newRuleSet: RuleSet) {
        ruleSet = newRuleSet
        ruleSetBox.value = newRuleSet
    }

    public func preview(urlString: String, sourceBundleID: String?) -> Result<RoutePreview, RoutePreviewError> {
        RoutePreviewer.preview(urlString: urlString, sourceBundleID: sourceBundleID, ruleSet: ruleSet)
    }

    public func exportRuleSet(to fileURL: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(ruleSet)
        try data.write(to: fileURL, options: .atomic)
    }

    public func importRuleSet(from fileURL: URL) throws {
        let text = try String(contentsOf: fileURL, encoding: .utf8)
        let decoded: RuleSet
        do {
            decoded = try JSONDecoder().decode(RuleSet.self, from: Data(text.utf8))
        } catch {
            throw RuleStoreError.malformedConfig(underlying: error)
        }
        guard decoded.version == 1 else {
            throw RuleStoreError.invalidVersion(decoded.version)
        }
        // Saved through the store so a write failure reaches the person waiting on the
        // import, unlike `updateRuleSet`, which only records it.
        try ruleStore.save(decoded)
        assign(decoded)
    }

    // MARK: Preferences

    func setShowsMenuBarIcon(_ shows: Bool) {
        preferences.set(shows, forKey: SluicePreferences.showsMenuBarIconKey)
        showsMenuBarIcon = shows
    }

    func setOpensAtLogin(_ opens: Bool) {
        do {
            if opens {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            lastError = nil
        } catch {
            lastError = "Couldn't change Open at Login: \(error.localizedDescription)"
        }
        refreshSystemState()
    }

    func requestBecomeDefault() {
        defaultBrowserClient.requestBecomeDefault()
    }

    func showError(_ message: String) {
        lastError = message
    }

    func dismissError() {
        lastError = nil
    }

    // MARK: Lookup

    func browser(_ bundleID: String) -> AppInfo? {
        installedBrowsers.first { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    func app(_ bundleID: String) -> AppInfo? {
        installedApps.first { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    func rulePosition(of id: Rule.ID?) -> Int? {
        guard let id else { return nil }
        return ruleSet.rules.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    // MARK: Factory

    public static func makeDefault() -> AppCoordinator {
        let store: RuleStore
        do {
            store = try FileSystemRuleStore()
        } catch {
            NSLog("AppCoordinator: FileSystemRuleStore init failed, using memory: %@", String(describing: error))
            store = InMemoryRuleStore()
        }
        return AppCoordinator(
            ruleStore: store,
            sourceDetector: SourceDetector(),
            opener: URLOpener(),
            history: try? RouteHistoryFile()
        )
    }
}

private final class RuleSetBox {
    var value: RuleSet
    init(value: RuleSet) {
        self.value = value
    }
}

private final class InMemoryRuleStore: RuleStore {
    private var ruleSet = RuleSet(version: 1, defaultBrowser: BundleID.safari, rules: [])
    private let lock = NSLock()

    func load() throws -> RuleSet {
        lock.lock()
        defer { lock.unlock() }
        return ruleSet
    }

    func save(_ ruleSet: RuleSet) throws {
        lock.lock()
        defer { lock.unlock() }
        self.ruleSet = ruleSet
    }
}
