import SwiftUI

struct MenuBarScene: Scene {
    let coordinator: AppCoordinator

    var body: some Scene {
        // Template image; macOS tints it for light and dark menu bars. Source:
        // docs/assets/generate_menu_bar_icon.py.
        MenuBarExtra(isInserted: isInserted) {
            MenuBarContent(coordinator: coordinator)
        } label: {
            Image("MenuBarIcon")
        }
        .menuBarExtraStyle(.menu)
    }

    private var isInserted: Binding<Bool> {
        Binding(
            get: { coordinator.showsMenuBarIcon },
            set: { coordinator.setShowsMenuBarIcon($0) }
        )
    }
}
