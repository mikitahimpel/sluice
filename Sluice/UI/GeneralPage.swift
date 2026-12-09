import AppKit
import SwiftUI
import UniformTypeIdentifiers
import SluiceCore

struct GeneralPage: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var importing = false
    @State private var pendingImport: URL?
    @State private var cliCopied = false

    /// Where the cask links the CLI. Other installs link it by hand with this command.
    private static let cliInBundle = "Contents/Helpers/sluice"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(title: "General")
                defaultBrowserSection
                appSection
                overrideSection
                commandLineSection
                backupSection
            }
            .padding([.horizontal, .bottom], RulesPage.pagePadding)
        }
        .toggleStyle(.switch)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            pendingImport = try? result.get()
        }
        .confirmationDialog(
            "Replace your rules?",
            isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
            presenting: pendingImport
        ) { url in
            Button("Replace", role: .destructive) { importRules(from: url) }
        } message: { _ in
            Text("The imported file replaces every rule and the fallback browser.")
        }
    }

    private var defaultBrowserSection: some View {
        SettingsSection("Default Browser") {
            if coordinator.isSluiceDefault {
                SettingsRow {
                    Label("Sluice receives every link you click", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } else {
                SettingsRow(detail: "macOS asks you to confirm.") {
                    Label("Sluice isn't receiving links", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                } trailing: {
                    Button("Make Default…") { coordinator.requestBecomeDefault() }
                        .buttonStyle(.glassProminent)
                }
            }
        }
    }

    private var appSection: some View {
        SettingsSection(
            "App",
            footer: "With the menu bar icon hidden, open Sluice again from Finder or Spotlight, or run `sluice settings`."
        ) {
            SettingsRow("Show in menu bar") {
                Toggle("Show in menu bar", isOn: menuBarBinding)
                    .labelsHidden()
                    .controlSize(.small)
            }
            Divider()
            SettingsRow("Open at login") {
                Toggle("Open at login", isOn: loginBinding)
                    .labelsHidden()
                    .controlSize(.small)
            }
        }
    }

    private var overrideSection: some View {
        SettingsSection("Choosing a Browser Yourself") {
            SettingsRow("Hold ⌥ Option while clicking a link") {
                Text("Sluice asks which browser to use")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var commandLineSection: some View {
        SettingsSection(
            "Command Line",
            footer: "Homebrew links `sluice` for you. Otherwise run this command once. Try `sluice --help`."
        ) {
            SettingsRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text("sluice")
                        .font(.body.monospaced())
                    Text(linkCommand)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            } trailing: {
                Button(cliCopied ? "Copied" : "Copy Command", systemImage: cliCopied ? "checkmark" : "doc.on.doc") {
                    copyLinkCommand()
                }
            }
        }
    }

    private var backupSection: some View {
        SettingsSection("Backup") {
            SettingsRow("Rules and fallback browser") {
                HStack {
                    Button("Import…") { importing = true }
                    Button("Export…", action: export)
                }
            }
        }
    }

    private var menuBarBinding: Binding<Bool> {
        Binding(get: { coordinator.showsMenuBarIcon }, set: { coordinator.setShowsMenuBarIcon($0) })
    }

    private var loginBinding: Binding<Bool> {
        Binding(get: { coordinator.opensAtLogin }, set: { coordinator.setOpensAtLogin($0) })
    }

    private var linkCommand: String {
        let cli = Bundle.main.bundleURL.appendingPathComponent(Self.cliInBundle).path
        return "ln -sf '\(cli)' ~/.local/bin/sluice"
    }

    private func copyLinkCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(linkCommand, forType: .string)
        withAnimation { cliCopied = true }
    }

    private func importRules(from url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            try coordinator.importRuleSet(from: url)
        } catch {
            coordinator.showError("Couldn't import rules: \(error)")
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "sluice-rules.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try coordinator.exportRuleSet(to: url)
        } catch {
            coordinator.showError("Couldn't export rules: \(error.localizedDescription)")
        }
    }
}

