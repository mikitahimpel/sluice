import AppKit
import SwiftUI
import SluiceSystem

/// An installed app's icon, or a dashed placeholder for one that isn't installed.
struct AppIcon: View {
    let app: AppInfo?
    var size: CGFloat = 18

    var body: some View {
        if let app {
            Image(nsImage: app.icon())
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "questionmark.app.dashed")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .foregroundStyle(.secondary)
        }
    }
}

/// Icon and name of an app, falling back to the bundle id for one that isn't installed.
struct AppLabel: View {
    let bundleID: String
    let app: AppInfo?
    var iconSize: CGFloat = 18

    var body: some View {
        Label {
            Text(app?.displayName ?? bundleID)
                .lineLimit(1)
                .truncationMode(.middle)
        } icon: {
            AppIcon(app: app, size: iconSize)
        }
    }
}
