import AppKit
import SwiftUI
import SluiceCore

enum MainWindow {
    static let id = "main"
    /// Host of the command URL that opens the window.
    static let openEvent = "settings"
    /// SwiftUI presents the window for any incoming URL containing this string, so it is
    /// the whole command URL: a web link that merely contains "settings" must not match.
    static let openEventURL = "\(SluiceIdentity.urlScheme)://\(openEvent)"

    @MainActor
    static func open() {
        NSWorkspace.shared.open(URL(string: openEventURL)!)
    }
}

/// Sluice is a menu bar agent. While its window is open it joins the Dock and ⌘-Tab, so
/// the window behaves like any other app's.
struct MainWindowTracker: View {
    var body: some View {
        Color.clear
            .onAppear {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate()
            }
            .onDisappear {
                NSApp.setActivationPolicy(.accessory)
            }
    }
}
