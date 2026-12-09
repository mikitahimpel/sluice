import SwiftUI
import SluiceCore

@main
struct SluiceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Sluice", id: MainWindow.id) {
            MainView()
                .environment(appDelegate.coordinator)
                .frame(minWidth: MainView.minimumWindowSize.width, minHeight: MainView.minimumWindowSize.height)
                .background(MainWindowTracker())
                // The desktop shows through the whole window, not only the sidebar.
                .containerBackground(.ultraThinMaterial, for: .window)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .defaultSize(width: 860, height: 560)
        .windowToolbarStyle(.unified)
        .defaultLaunchBehavior(.suppressed)
        .handlesExternalEvents(matching: [MainWindow.openEventURL])

        MenuBarScene(coordinator: appDelegate.coordinator)
    }
}
