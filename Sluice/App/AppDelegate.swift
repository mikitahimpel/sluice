import AppKit
import SluiceCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator: AppCoordinator

    override init() {
        self.coordinator = AppCoordinator.makeDefault()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A plain launch (Finder, Spotlight, `open`) opens the window when there's no
        // other way in: the menu bar icon is hidden, or Sluice isn't receiving links yet.
        // Launches for a clicked link or at login stay silent.
        guard Self.isPlainLaunch() else { return }
        if !coordinator.showsMenuBarIcon || !coordinator.isSluiceDefault {
            MainWindow.open()
        }
    }

    /// Sluice keeps running with no window and no menu bar icon: it is the default
    /// browser and has to answer the next click at once.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainWindow.open()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let optionHeld = NSEvent.modifierFlags.contains(.option)
        let commands = urls.filter { $0.scheme == SluiceIdentity.urlScheme }
        let links = urls.filter { $0.scheme != SluiceIdentity.urlScheme }
        commands.forEach(handleCommand)
        guard !links.isEmpty else { return }
        if optionHeld {
            coordinator.handleWithOverride(urls: links)
        } else {
            coordinator.handle(urls: links)
        }
    }

    /// `sluice://settings` opens the window; `sluice://reload` rereads the rules.
    private func handleCommand(_ url: URL) {
        switch url.host {
        case MainWindow.openEvent:
            // SwiftUI presents the window for this event; see `handlesExternalEvents`.
            break
        case "reload":
            coordinator.reloadFromDisk()
        #if DEBUG
        case "snapshot":
            DebugSnapshot.write(DebugSnapshot.frontWindow(), to: DebugSnapshot.path(in: url))
        case "add-rule":
            coordinator.page = .rules
            MainWindow.open()
            NotificationCenter.default.post(name: DebugSnapshot.addRule, object: nil)
            DebugSnapshot.writeLater(to: DebugSnapshot.path(in: url))
        case "ai-rules":
            coordinator.page = .rules
            MainWindow.open()
            NotificationCenter.default.post(name: DebugSnapshot.aiRules, object: nil)
            // `?window=main` captures the window behind the sheet instead of the sheet.
            let sheetOnly = url.query()?.contains("window=main") != true
            DebugSnapshot.writeLater(to: DebugSnapshot.path(in: url), includingSheet: sheetOnly)
        case "override":
            coordinator.handleWithOverride(urls: [URL(string: "https://www.figma.com/file/demo")!])
            DebugSnapshot.writeLater(to: DebugSnapshot.path(in: url))
        case "page":
            coordinator.page = MainPage(rawValue: url.lastPathComponent) ?? .rules
            MainWindow.open()
        #endif
        default:
            NSLog("AppDelegate: unknown command %@", url.absoluteString)
        }
    }

    private static func isPlainLaunch() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return true }
        guard event.eventID == kAEOpenApplication else { return false }
        let launchedAtLogin = event.paramDescriptor(forKeyword: keyAEPropData)?
            .enumCodeValue == keyAELaunchedAsLogInItem
        return !launchedAtLogin
    }
}
