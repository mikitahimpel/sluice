import SwiftUI

enum MainPage: String, Hashable, CaseIterable, Identifiable {
    case rules, activity, general

    var id: Self { self }

    var title: String {
        switch self {
        case .rules: return "Rules"
        case .activity: return "Activity"
        case .general: return "General"
        }
    }

    var systemImage: String {
        switch self {
        case .rules: return "arrow.triangle.branch"
        case .activity: return "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .general: return "gearshape"
        }
    }
}

/// The window shell: a glass sidebar floating over the translucent window, and the page.
/// Built by hand because `NavigationSplitView` draws a flush sidebar in this window.
struct MainView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var showsTester = false

    /// Tall enough that the largest sheet, Generate with AI, fits inside the window.
    static let minimumWindowSize = CGSize(width: 720, height: 540)
    static let sidebarWidth: CGFloat = 200
    static let testerWidth: CGFloat = 380
    /// Gap between the floating sidebar and the window edge, as in macOS 26 apps.
    static let sidebarInset: CGFloat = 8
    static let sidebarCornerRadius: CGFloat = 18
    /// Space between the title bar, which holds the window buttons, and the first item.
    static let sidebarTopGap: CGFloat = 8

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
                .frame(width: Self.sidebarWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, Self.sidebarInset)
                .padding(.bottom, Self.sidebarInset)
                // Only the glass reaches up under the title bar, and it takes no clicks,
                // so the window's close, minimize and zoom buttons get every event.
                .background {
                    RoundedRectangle(cornerRadius: Self.sidebarCornerRadius)
                        .fill(.clear)
                        .glassEffect(.regular, in: .rect(cornerRadius: Self.sidebarCornerRadius))
                        .padding(Self.sidebarInset)
                        .ignoresSafeArea(edges: .top)
                        .allowsHitTesting(false)
                }

            NavigationStack {
                page
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar(removing: .title)
        .toolbar {
            // On every page, which also keeps the title bar the same height everywhere.
            ToolbarSpacer(.flexible)
            ToolbarItem {
                // A popover floats over the page instead of a column that squeezes it.
                Button("Test a Link", systemImage: "link") { showsTester.toggle() }
                    .help("See where a link would open")
                    .keyboardShortcut("t", modifiers: [.command, .shift])
                    .disabled(coordinator.presentsSheet)
                    .popover(isPresented: $showsTester, arrowEdge: .bottom) {
                        URLTester()
                            .frame(width: MainView.testerWidth)
                            .fixedSize(horizontal: false, vertical: true)
                    }
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { coordinator.lastError != nil },
                set: { if !$0 { coordinator.dismissError() } }
            )
        ) {
            Button("OK", role: .cancel) { coordinator.dismissError() }
        } message: {
            Text(coordinator.lastError ?? "")
        }
    }

    @ViewBuilder
    private var page: some View {
        switch coordinator.page {
        case .rules: RulesPage()
        case .activity: ActivityPage()
        case .general: GeneralPage()
        }
    }
}

private struct Sidebar: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: MainView.sidebarTopGap)
            VStack(spacing: 2) {
                ForEach(MainPage.allCases) { page in
                    SidebarRow(page: page, isSelected: coordinator.page == page) {
                        coordinator.page = page
                    }
                }
            }
            .padding(.horizontal, 10)
            Spacer(minLength: 0)
            if !coordinator.isSluiceDefault {
                NotDefaultBanner()
                    .padding(10)
            }
        }
    }
}

/// A sidebar item with a quiet grey selection, calmer than the accent-filled list row.
private struct SidebarRow: View {
    let page: MainPage
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(page.title, systemImage: page.systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(isSelected ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 9))
                .contentShape(.rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .fontWeight(isSelected ? .semibold : .regular)
        .foregroundStyle(isSelected ? .primary : .secondary)
    }
}

/// Until Sluice is the default browser no click reaches the rules, so the sidebar says
/// so on every page.
private struct NotDefaultBanner: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Not receiving links", systemImage: "exclamationmark.triangle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.orange)
            Text("Make Sluice the default browser so links go through your rules.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Make Default…") { coordinator.requestBecomeDefault() }
                .buttonStyle(.glassProminent)
                .controlSize(.small)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }
}

/// A page's large title and one-line summary, drawn in the content because the window
/// title bar holds only the toolbar's glass buttons.
struct PageHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.largeTitle.weight(.bold))
            if let subtitle {
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The rounded surface page content sits on. A lighter tint of the text colour plus a
/// hairline, so it stands off the translucent window over a dark or light desktop alike.
struct ContentCard: ViewModifier {
    static let cornerRadius: CGFloat = 14
    static let fillOpacity = 0.07
    static let edgeOpacity = 0.10

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        content
            .background(Color.primary.opacity(Self.fillOpacity), in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(Self.edgeOpacity), lineWidth: 1))
    }
}

extension View {
    func contentCard() -> some View {
        modifier(ContentCard())
    }
}
