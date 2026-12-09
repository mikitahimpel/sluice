import SwiftUI
import SluiceCore
import SluiceSystem

/// Shows where a link would open as you type, without opening it.
struct URLTester: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var link = ""
    @State private var sourceApp: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection("Test a Link") {
                TextField("Link", text: $link, prompt: Text("https://…"), axis: .vertical)
                    .labelsHidden()
                    .lineLimit(1...4)
                    .autocorrectionDisabled()
                Divider()
                SettingsRow("Clicked in") {
                    AppChooser(
                        selection: $sourceApp,
                        apps: coordinator.installedApps,
                        placeholder: "Any App",
                        allowsNone: true
                    )
                }
            }
            if let result {
                resultSection(result)
            }
        }
        .padding(18)
    }

    private var result: Result<RoutePreview, RoutePreviewError>? {
        guard !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return coordinator.preview(urlString: link, sourceBundleID: sourceApp)
    }

    @ViewBuilder
    private func resultSection(_ result: Result<RoutePreview, RoutePreviewError>) -> some View {
        switch result {
        case .failure:
            Label("Not a link. Start it with https://.", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .padding(.horizontal, 4)
        case .success(let preview):
            SettingsSection("Opens in") {
                AppLabel(bundleID: preview.target, app: coordinator.browser(preview.target), iconSize: 22)
                    .font(.title3.weight(.semibold))
                Divider()
                SettingsRow("Because") {
                    Text(reason(for: preview)).foregroundStyle(.secondary)
                }
                if let profile = preview.chromeProfile {
                    SettingsRow("Profile") {
                        Text(profile).foregroundStyle(.secondary)
                    }
                }
                if preview.didUnwrap {
                    Divider()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Unwrapped to")
                        Text(preview.unwrappedURL.absoluteString)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .lineLimit(3)
                            .truncationMode(.middle)
                    }
                }
            }
        }
    }

    private func reason(for preview: RoutePreview) -> String {
        guard let rule = preview.matchedRule, let position = coordinator.rulePosition(of: rule.id) else {
            return "No rule matches"
        }
        return "Rule \(position)"
    }
}
