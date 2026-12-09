import Foundation

/// Names the app and the CLI must agree on. The CLI runs outside the app bundle, so it
/// can't read these from `Bundle.main`.
public enum SluiceIdentity {
    public static let bundleID = "com.mikitahimpel.sluice"

    /// Scheme the app answers for its own commands, e.g. `sluice://settings`.
    public static let urlScheme = "sluice"

    /// Posted by anyone who changes `rules.json` or the app's preferences outside the app.
    public static let configDidChange = Notification.Name("com.mikitahimpel.sluice.configDidChange")

    public static func supportDirectory() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return appSupport.appendingPathComponent("Sluice", isDirectory: true)
    }

    public static func postConfigDidChange() {
        DistributedNotificationCenter.default().postNotificationName(
            configDidChange,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }
}

/// Preferences shared by the app and the CLI, stored in the app's defaults domain.
public enum SluicePreferences {
    public static let showsMenuBarIconKey = "showsMenuBarIcon"

    public static var defaults: UserDefaults {
        UserDefaults(suiteName: SluiceIdentity.bundleID) ?? .standard
    }

    public static func registerDefaults(in defaults: UserDefaults) {
        defaults.register(defaults: [showsMenuBarIconKey: true])
    }

    public static var showsMenuBarIcon: Bool {
        get {
            let store = defaults
            registerDefaults(in: store)
            return store.bool(forKey: showsMenuBarIconKey)
        }
        set {
            defaults.set(newValue, forKey: showsMenuBarIconKey)
        }
    }
}
