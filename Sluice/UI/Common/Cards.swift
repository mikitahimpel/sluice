import SwiftUI

/// A titled group on a content card: an optional control beside the title, and an
/// optional note under the card. Every page and sheet builds its groups from this.
struct SettingsSection<Content: View, Accessory: View>: View {
    let title: String
    let footer: String?
    let accessory: Accessory
    let content: Content

    init(
        _ title: String,
        footer: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Text(title)
                    .font(.headline)
                Spacer(minLength: 12)
                accessory
                    .controlSize(.small)
                    .fixedSize()
            }
            .padding(.horizontal, 4)
            .frame(minHeight: 24)

            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentCard()

            if let footer {
                Text(.init(footer))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// One settings line: the label on the left and its control on the right, both centred
/// on the same line however many lines the label takes.
struct SettingsRow<Label: View, Trailing: View>: View {
    /// Rows with a single-line label and a small control share this height.
    private static var minimumHeight: CGFloat { 28 }

    let label: Label
    let detail: String?
    let trailing: Trailing

    init(
        detail: String? = nil,
        @ViewBuilder label: () -> Label,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.label = label()
        self.detail = detail
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                label
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
                .fixedSize()
        }
        .frame(minHeight: Self.minimumHeight)
    }
}

extension SettingsRow where Label == Text {
    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.init(label: { Text(title) }, trailing: trailing)
    }
}

/// The bottom row of a sheet: an optional note or destructive action on the left, Cancel
/// and the main action on the right.
struct SheetButtons<Leading: View>: View {
    let confirmTitle: String
    let canConfirm: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            leading()
            Spacer(minLength: 12)
            Button("Cancel", role: .cancel, action: onCancel)
                .keyboardShortcut(.cancelAction)
            Button(confirmTitle, action: onConfirm)
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.glassProminent)
                .disabled(!canConfirm)
        }
        .controlSize(.large)
    }
}

/// Space around a sheet's content.
let sheetPadding: CGFloat = 24
