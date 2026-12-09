import SwiftUI
import SluiceCore
import SluiceSystem

/// The editable form of a rule. Kept apart from `Rule` because a half-filled rule (no
/// app chosen yet) isn't a valid `Rule`.
struct RuleDraft: Identifiable {
    enum Kind: Hashable {
        case sourceApp
        case urlHost
    }

    let id: UUID
    let isNew: Bool
    var enabled = true
    var kind = Kind.sourceApp
    var sourceApp: String?
    var hostGlob = ""
    var target: String?
    var chromeProfile: String?

    init() {
        id = UUID()
        isNew = true
    }

    init(rule: Rule) {
        id = rule.id
        isNew = false
        enabled = rule.enabled
        target = rule.target
        chromeProfile = rule.chromeProfile
        switch rule.match {
        case .sourceApp(let bundleID):
            kind = .sourceApp
            sourceApp = bundleID
        case .urlHost(let glob):
            kind = .urlHost
            hostGlob = glob
        }
    }

    private var trimmedGlob: String {
        hostGlob.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Why the draft can't be saved yet, or nil when it can.
    var missingPart: String? {
        switch kind {
        case .sourceApp where sourceApp == nil:
            return "Choose the app the link is clicked in."
        case .urlHost where trimmedGlob.isEmpty:
            return "Enter the host the link goes to."
        default:
            break
        }
        return target == nil ? "Choose a browser." : nil
    }

    var rule: Rule? {
        guard missingPart == nil, let target else { return nil }
        let match: Match = switch kind {
        case .sourceApp: .sourceApp(bundleID: sourceApp ?? "")
        case .urlHost: .urlHost(glob: trimmedGlob)
        }
        return Rule(
            id: id,
            enabled: enabled,
            match: match,
            target: target,
            chromeProfile: target == BundleID.chrome ? chromeProfile : nil
        )
    }
}

struct RuleEditor: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var draft: RuleDraft
    let onSave: (Rule) -> Void
    let onCancel: () -> Void

    init(draft: RuleDraft, onSave: @escaping (Rule) -> Void, onCancel: @escaping () -> Void) {
        _draft = State(initialValue: draft)
        self.onSave = onSave
        self.onCancel = onCancel
    }

    private static let sheetWidth: CGFloat = 520
    private static let hostFieldWidth: CGFloat = 240

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection("When a link") {
                SettingsRow("Matches") {
                    Picker("Matches", selection: $draft.kind) {
                        Text("Clicked in an app").tag(RuleDraft.Kind.sourceApp)
                        Text("Goes to a website").tag(RuleDraft.Kind.urlHost)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Divider()
                switch draft.kind {
                case .sourceApp:
                    SettingsRow("App") {
                        AppChooser(selection: $draft.sourceApp, apps: coordinator.installedApps)
                    }
                case .urlHost:
                    SettingsRow("Host") {
                        TextField("Host", text: $draft.hostGlob, prompt: Text("*.figma.com"))
                            .labelsHidden()
                            .font(.body.monospaced())
                            .autocorrectionDisabled()
                            .frame(width: Self.hostFieldWidth)
                    }
                }
            }

            SettingsSection("Open it in", footer: hostHelp) {
                SettingsRow("Browser") {
                    Picker("Browser", selection: $draft.target) {
                        if draft.target == nil {
                            Text("Choose…").tag(String?.none)
                        }
                        ForEach(coordinator.installedBrowsers) { browser in
                            AppLabel(bundleID: browser.bundleID, app: browser, iconSize: 16)
                                .tag(Optional(browser.bundleID))
                        }
                    }
                    .labelsHidden()
                }
                if draft.target == BundleID.chrome {
                    Divider()
                    SettingsRow("Profile") {
                        Picker("Profile", selection: $draft.chromeProfile) {
                            Text("Last used").tag(String?.none)
                            ForEach(coordinator.chromeProfiles) { profile in
                                Text(profileLabel(profile)).tag(Optional(profile.directory))
                            }
                        }
                        .labelsHidden()
                    }
                }
            }

            SheetButtons(
                confirmTitle: draft.isNew ? "Add Rule" : "Save",
                canConfirm: draft.rule != nil,
                onCancel: onCancel,
                onConfirm: { if let rule = draft.rule { onSave(rule) } }
            ) {
                if let missing = draft.missingPart {
                    Text(missing)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(sheetPadding)
        .frame(width: Self.sheetWidth)
        .animation(.snappy, value: draft.kind)
        .animation(.snappy, value: draft.target)
    }

    private var hostHelp: String? {
        guard draft.kind == .urlHost else { return nil }
        return "`*` matches any run of characters and `?` one character. `*.github.com` matches every GitHub subdomain but not github.com itself."
    }

    private func profileLabel(_ profile: ChromeProfile) -> String {
        guard let userName = profile.userName else { return profile.name }
        return "\(profile.name) — \(userName)"
    }
}
