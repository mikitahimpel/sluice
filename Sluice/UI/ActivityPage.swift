import SwiftUI
import SluiceCore

struct ActivityPage: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Activity", subtitle: "Recent links, newest first")
            table
                .contentCard()
        }
        .padding([.horizontal, .bottom], RulesPage.pagePadding)
    }

    private var table: some View {
        Table(rows) {
            TableColumn("Time") { row in
                Text(row.event.timestamp, format: .dateTime.hour().minute().second())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .width(min: 70, ideal: 80, max: 100)
            TableColumn("Link") { row in
                Text(row.event.url.absoluteString)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.event.url.absoluteString)
            }
            .width(min: 160)
            TableColumn("Clicked in") { row in
                if let source = row.event.sourceBundleID {
                    AppLabel(bundleID: source, app: coordinator.app(source), iconSize: 16)
                } else {
                    Text("Unknown").foregroundStyle(.secondary)
                }
            }
            .width(min: 90, ideal: 110)
            TableColumn("Opened in") { row in
                AppLabel(bundleID: row.event.target, app: coordinator.browser(row.event.target), iconSize: 16)
            }
            .width(min: 90, ideal: 100)
            TableColumn("By") { row in
                Text(reason(for: row.event))
                    .foregroundStyle(.secondary)
            }
            .width(min: 60, ideal: 80, max: 120)
        }
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView(
                    "No Links Yet",
                    systemImage: "link",
                    description: Text("Links Sluice opens show up here, with the rule that sent them.")
                )
            }
        }
        .scrollContentBackground(.hidden)
        .alternatingRowBackgrounds(.disabled)
    }

    private var rows: [ActivityRow] {
        coordinator.recentRoutes.enumerated().map { ActivityRow(id: $0.offset, event: $0.element) }
    }

    private func reason(for event: RouteEvent) -> String {
        guard event.matchedRuleID != nil else { return "No rule" }
        guard let position = coordinator.rulePosition(of: event.matchedRuleID) else {
            return "Deleted rule"
        }
        return "Rule \(position)"
    }
}

private struct ActivityRow: Identifiable {
    let id: Int
    let event: RouteEvent
}
