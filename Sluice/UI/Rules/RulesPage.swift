import SwiftUI
import SluiceCore
import SluiceSystem

struct RulesPage: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var selection = Set<Rule.ID>()
    @State private var editing: RuleDraft?
    @State private var showsAIRules = false

    private var rules: [Rule] { coordinator.ruleSet.rules }

    /// Space around the page content, matching the sidebar's distance from the window.
    static let pagePadding: CGFloat = 24

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Rules", subtitle: subtitle)

            Group {
                if rules.isEmpty {
                    EmptyRulesRow(
                        fallbackName: coordinator.browserResolver.displayName(for: coordinator.ruleSet.defaultBrowser),
                        onAdd: { editing = RuleDraft() },
                        onGenerate: { showsAIRules = true }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ruleList
                }
            }
            .contentCard()

            HStack {
                Text("Everything else opens in")
                    .foregroundStyle(.secondary)
                Spacer()
                BrowserPicker(
                    title: "Everything else opens in",
                    selection: fallbackBinding,
                    browsers: coordinator.installedBrowsers
                )
                .labelsHidden()
                .fixedSize()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentCard()
        }
        .padding([.horizontal, .bottom], Self.pagePadding)
        .toolbar { toolbar }
        .sheet(item: $editing) { draft in
            RuleEditor(draft: draft) { saved in
                coordinator.editRules { $0.replaceRule(saved) }
                editing = nil
            } onCancel: {
                editing = nil
            }
        }
        .sheet(isPresented: $showsAIRules) {
            AIRulesSheet()
        }
        .onChange(of: editing != nil || showsAIRules, initial: true) { _, presenting in
            coordinator.presentsSheet = presenting
        }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: DebugSnapshot.addRule)) { _ in
            editing = RuleDraft()
        }
        .onReceive(NotificationCenter.default.publisher(for: DebugSnapshot.aiRules)) { _ in
            showsAIRules = true
        }
        #endif
    }

    private var ruleList: some View {
        List(selection: $selection) {
            ForEach(Array(rules.enumerated()), id: \.element.id) { offset, rule in
                RuleRow(position: offset + 1, rule: rule)
                    .tag(rule.id)
            }
            .onMove { source, destination in
                coordinator.editRules { $0.moveRules(fromOffsets: source, toOffset: destination) }
            }
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: Rule.ID.self) { ids in
            contextMenu(for: ids)
        } primaryAction: { ids in
            edit(ids)
        }
        .onDeleteCommand { delete(selection) }
    }

    private var subtitle: String {
        let enabled = rules.filter(\.enabled).count
        switch rules.count {
        case 0: return "Send links to the right browser"
        case enabled: return "\(rules.count == 1 ? "1 rule" : "\(rules.count) rules"), first match wins"
        default: return "\(enabled) of \(rules.count) on, first match wins"
        }
    }

    private var fallbackBinding: Binding<String> {
        Binding(
            get: { coordinator.ruleSet.defaultBrowser },
            set: { browser in coordinator.editRules { $0.defaultBrowser = browser } }
        )
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button("Generate with AI", systemImage: "sparkles") { showsAIRules = true }
                .help("Write rules with any AI chat")
                .disabled(coordinator.presentsSheet)
            Button("Add Rule", systemImage: "plus") { editing = RuleDraft() }
                .help("Add a rule")
                .keyboardShortcut("n")
                .disabled(coordinator.presentsSheet)
        }
    }

    @ViewBuilder
    private func contextMenu(for ids: Set<Rule.ID>) -> some View {
        if ids.count == 1, let id = ids.first, let rule = rules.first(where: { $0.id == id }) {
            Button("Edit…") { edit(ids) }
            Button(rule.enabled ? "Turn Off" : "Turn On") {
                coordinator.editRules { $0.setRule(id: id, enabled: !rule.enabled) }
            }
            Button("Duplicate") { duplicate(rule) }
            Divider()
        }
        if !ids.isEmpty {
            Button("Delete", role: .destructive) { delete(ids) }
        }
    }

    private func edit(_ ids: Set<Rule.ID>) {
        guard ids.count == 1, let id = ids.first, let rule = rules.first(where: { $0.id == id }) else {
            return
        }
        editing = RuleDraft(rule: rule)
    }

    private func duplicate(_ rule: Rule) {
        let copy = Rule(match: rule.match, target: rule.target, chromeProfile: rule.chromeProfile)
        let position = (coordinator.rulePosition(of: rule.id) ?? rules.count) + 1
        coordinator.editRules { try $0.insertRule(copy, atPosition: position) }
    }

    private func delete(_ ids: Set<Rule.ID>) {
        coordinator.editRules { ruleSet in
            ids.forEach { ruleSet.removeRule(id: $0) }
        }
        selection.subtract(ids)
    }
}

private struct EmptyRulesRow: View {
    let fallbackName: String
    let onAdd: () -> Void
    let onGenerate: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No Rules Yet", systemImage: "arrow.triangle.branch")
        } description: {
            Text("Every link opens in \(fallbackName). Add a rule to send links from an app, or to a website, somewhere else.")
        } actions: {
            Button("Add Rule", action: onAdd)
                .buttonStyle(.glassProminent)
            Button("Generate with AI", systemImage: "sparkles", action: onGenerate)
                .buttonStyle(.glass)
        }
    }
}

struct RuleRow: View {
    @Environment(AppCoordinator.self) private var coordinator
    let position: Int
    let rule: Rule

    var body: some View {
        HStack(spacing: 12) {
            Toggle("On", isOn: enabledBinding)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .help(rule.enabled ? "Turn off" : "Turn on")

            Text("\(position)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(minWidth: 16, alignment: .trailing)

            HStack(spacing: 10) {
                matchLabel
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                targetLabel
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .opacity(rule.enabled ? 1 : 0.5)
        }
        .padding(.vertical, 3)
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { rule.enabled },
            set: { enabled in coordinator.editRules { $0.setRule(id: rule.id, enabled: enabled) } }
        )
    }

    @ViewBuilder
    private var matchLabel: some View {
        switch rule.match {
        case .sourceApp(let bundleID):
            VStack(alignment: .leading, spacing: 1) {
                Text("Clicked in")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                AppLabel(bundleID: bundleID, app: coordinator.app(bundleID))
            }
        case .urlHost(let glob):
            VStack(alignment: .leading, spacing: 1) {
                Text("Link to")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label {
                    Text(glob)
                        .font(.body.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                } icon: {
                    Image(systemName: "globe")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var targetLabel: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(profileName.map { "Opens in · \($0)" } ?? "Opens in")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            AppLabel(bundleID: rule.target, app: coordinator.browser(rule.target))
        }
    }

    private var profileName: String? {
        guard let directory = rule.chromeProfile else { return nil }
        return coordinator.chromeProfiles.first { $0.directory == directory }?.name ?? directory
    }
}
