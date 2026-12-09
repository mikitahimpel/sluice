import SwiftUI
import SluiceSystem

/// A pop-up button for picking one of many apps, with search. A plain `Picker` menu is
/// unusable with the hundreds of apps on a typical Mac.
struct AppChooser: View {
    @Binding var selection: String?
    let apps: [AppInfo]
    var placeholder = "Choose an App…"
    var allowsNone = false

    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            HStack(spacing: 6) {
                if let selection {
                    AppLabel(bundleID: selection, app: apps.first { $0.bundleID == selection }, iconSize: 16)
                } else {
                    Text(placeholder)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            AppSearchList(apps: apps, allowsNone: allowsNone, noneTitle: placeholder) { picked in
                selection = picked
                isPresented = false
            }
            .frame(width: 320, height: 360)
        }
    }
}

private struct AppSearchList: View {
    let apps: [AppInfo]
    let allowsNone: Bool
    let noneTitle: String
    let onPick: (String?) -> Void

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var filtered: [AppInfo] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return apps }
        return apps.filter {
            $0.displayName.localizedCaseInsensitiveContains(trimmed)
                || $0.bundleID.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit { if let first = filtered.first { onPick(first.bundleID) } }
                .padding(10)
            List {
                if allowsNone && query.isEmpty {
                    Button(noneTitle) { onPick(nil) }
                        .buttonStyle(.plain)
                }
                ForEach(filtered) { app in
                    Button {
                        onPick(app.bundleID)
                    } label: {
                        HStack {
                            AppIcon(app: app, size: 20)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(app.displayName)
                                Text(app.bundleID)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.plain)
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
        .onAppear { searchFocused = true }
    }
}

/// Browsers are few, so a native menu picker fits.
struct BrowserPicker: View {
    let title: String
    @Binding var selection: String
    let browsers: [AppInfo]

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(browsers) { browser in
                AppLabel(bundleID: browser.bundleID, app: browser, iconSize: 16)
                    .tag(browser.bundleID)
            }
            if !browsers.contains(where: { $0.bundleID == selection }) {
                Text("\(selection) (not installed)").tag(selection)
            }
        }
    }
}
