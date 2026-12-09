import SwiftUI
import SluiceSystem

/// The browser chooser shown for an ⌥-click: a glass panel of browser icons. Click one,
/// or press its number; Escape cancels.
struct OverridePickerView: View {
    let urls: [URL]
    let browsers: [AppInfo]
    let onPick: (String) -> Void
    let onCancel: () -> Void

    @FocusState private var focused: Bool

    /// Browsers past nine have no number key but can still be clicked.
    private static let numberedBrowserLimit = 9
    private static let columns = [GridItem(.adaptive(minimum: 84), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(urls.count == 1 ? "Open Link In" : "Open \(urls.count) Links In")
                    .font(.headline)
                Text(urls.first?.host() ?? urls.first?.absoluteString ?? "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            GlassEffectContainer(spacing: 8) {
                LazyVGrid(columns: Self.columns, spacing: 8) {
                    ForEach(Array(browsers.enumerated()), id: \.element.id) { index, browser in
                        BrowserTile(
                            browser: browser,
                            shortcut: index < Self.numberedBrowserLimit ? index + 1 : nil
                        ) {
                            onPick(browser.bundleID)
                        }
                    }
                }
            }

            Text("Press a number, or Esc to cancel")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .frame(width: 380)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(characters: .decimalDigits) { press in
            pick(number: press.characters)
        }
        .onKeyPress(.escape) {
            onCancel()
            return .handled
        }
        .onAppear { focused = true }
    }

    private func pick(number: String) -> KeyPress.Result {
        guard let digit = Int(number), digit >= 1, digit <= min(browsers.count, Self.numberedBrowserLimit) else {
            return .ignored
        }
        onPick(browsers[digit - 1].bundleID)
        return .handled
    }
}

private struct BrowserTile: View {
    let browser: AppInfo
    let shortcut: Int?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                AppIcon(app: browser, size: 40)
                Text(browser.displayName)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .overlay(alignment: .topTrailing) {
                if let shortcut {
                    Text("\(shortcut)")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
            }
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
        .help(browser.bundleID)
    }
}
