import AppKit
import SwiftUI
import SluiceCore
import SluiceSystem

/// Hands the person a prompt for any AI chat and takes back the JSON it writes. Sluice
/// itself makes no network requests.
struct AIRulesSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @State private var reply = ""
    @State private var copied = false

    /// Caps on the lists in the prompt, so it stays small enough to paste anywhere.
    private static let promptBrowserLimit = 20
    private static let promptAppLimit = 40
    private static let sheetWidth: CGFloat = 600
    private static let promptHeight: CGFloat = 96
    private static let replyHeight: CGFloat = 84

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection("1. Copy this prompt into any AI chat") {
                Button(copied ? "Copied" : "Copy Prompt", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    copyPrompt()
                }
            } content: {
                ScrollView {
                    Text(prompt)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: Self.promptHeight)
            }

            SettingsSection("2. Paste its reply") {
                Button("Paste", systemImage: "doc.on.clipboard") {
                    reply = NSPasteboard.general.string(forType: .string) ?? reply
                }
            } content: {
                TextEditor(text: $reply)
                    .font(.caption.monospaced())
                    .scrollContentBackground(.hidden)
                    .frame(height: Self.replyHeight)
            }

            status
                .font(.callout)
                .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.top, -12)

            SheetButtons(
                confirmTitle: "Add Rules",
                canConfirm: parsed != nil,
                onCancel: { dismiss() },
                onConfirm: { apply(replacing: false) }
            ) {
                Button("Replace All Rules", role: .destructive) { apply(replacing: true) }
                    .disabled(parsed == nil)
            }
        }
        .padding(sheetPadding)
        .frame(width: Self.sheetWidth)
    }

    private var parsed: RuleSet? {
        try? RuleSetDecoder.decode(reply, fallbackDefault: coordinator.ruleSet.defaultBrowser)
    }

    @ViewBuilder
    private var status: some View {
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            Text("Agents can skip this: `sluice import - --append` reads the same JSON.")
                .foregroundStyle(.secondary)
        } else {
            switch Result(catching: {
                try RuleSetDecoder.decode(trimmed, fallbackDefault: coordinator.ruleSet.defaultBrowser)
            }) {
            case .success(let ruleSet):
                Label(
                    "\(ruleSet.rules.count) rules, then \(coordinator.browserResolver.displayName(for: ruleSet.defaultBrowser))",
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundStyle(.green)
            case .failure(let error):
                Label(String(describing: error), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func apply(replacing: Bool) {
        guard let incoming = parsed else { return }
        coordinator.editRules { ruleSet in
            if replacing {
                ruleSet = incoming
            } else {
                ruleSet.rules.append(contentsOf: incoming.rules)
            }
        }
        dismiss()
    }

    private func copyPrompt() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
        withAnimation { copied = true }
    }

    private var prompt: String {
        let browsers = coordinator.installedBrowsers
            .prefix(Self.promptBrowserLimit)
            .map { "  - \($0.bundleID) (\($0.displayName))" }
            .joined(separator: "\n")
        let apps = coordinator.installedApps
            .filter { !$0.bundleID.hasPrefix("com.apple.") || $0.bundleID == BundleID.safari }
            .prefix(Self.promptAppLimit)
            .map { "  - \($0.bundleID) (\($0.displayName))" }
            .joined(separator: "\n")
        return """
        You are configuring Sluice, a macOS app that opens each clicked link in a browser chosen by rules. The first matching rule wins; other links open in "defaultBrowser". Reply with ONLY JSON in this shape:

        {
          "defaultBrowser": "<browser bundle id>",
          "rules": [
            { "match": { "type": "sourceApp", "bundleID": "<app bundle id>" }, "target": "<browser bundle id>" },
            { "match": { "type": "urlHost", "glob": "*.example.com" }, "target": "<browser bundle id>", "chromeProfile": "Profile 1" }
          ]
        }

        - "sourceApp" matches the app the link was clicked in. "urlHost" matches the link's host; * is any run of characters, ? one character.
        - "chromeProfile" is optional and only for com.google.Chrome.
        - Use only bundle ids from these lists.

        Browsers:
        \(browsers)

        Apps:
        \(apps)

        What I want (replace this line): send Slack links to Chrome, Figma links to the Figma app, everything else to Safari.
        """
    }
}
