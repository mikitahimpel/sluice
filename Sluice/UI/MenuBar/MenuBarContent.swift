import AppKit
import SwiftUI
import SluiceCore

struct MenuBarContent: View {
    let coordinator: AppCoordinator
    @Environment(\.openWindow) private var openWindow

    /// Routes listed in the menu; the window's Activity page has the rest.
    private static let menuRouteLimit = 8

    var body: some View {
        if coordinator.isSluiceDefault {
            Text(statusText)
        } else {
            Button("Make Sluice the Default Browser…", systemImage: "exclamationmark.triangle") {
                coordinator.requestBecomeDefault()
            }
        }

        Divider()

        Button("Open Sluice…") {
            openWindow(id: MainWindow.id)
            NSApp.activate()
        }
            .keyboardShortcut(",")

        Menu("Recent Links") {
            let events = coordinator.recentRoutes.prefix(Self.menuRouteLimit)
            if events.isEmpty {
                Text("No links routed yet")
            } else {
                ForEach(Array(events.enumerated()), id: \.offset) { _, event in
                    Text(label(for: event))
                }
            }
        }

        Divider()

        Button("Quit Sluice") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var statusText: String {
        let count = coordinator.ruleSet.rules.filter(\.enabled).count
        switch count {
        case 0: return "Every link opens in \(fallbackName)"
        case 1: return "Routing with 1 rule"
        default: return "Routing with \(count) rules"
        }
    }

    private var fallbackName: String {
        coordinator.browserResolver.displayName(for: coordinator.ruleSet.defaultBrowser)
    }

    private func label(for event: RouteEvent) -> String {
        let host = event.url.host() ?? event.url.absoluteString
        let browser = coordinator.browserResolver.displayName(for: event.target)
        return "\(host)  →  \(browser)"
    }
}
