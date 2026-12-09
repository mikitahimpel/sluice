import AppKit
import SwiftUI
import SluiceSystem

/// A borderless floating panel for the ⌥-click chooser. The SwiftUI view draws its own
/// glass, so the panel itself is transparent.
@MainActor
final class OverridePickerWindowController: NSWindowController, NSWindowDelegate {
    private let onPick: (String) -> Void
    private let onCancel: () -> Void
    private var finished = false

    init(
        urls: [URL],
        browsers: [AppInfo],
        onPick: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.onPick = onPick
        self.onCancel = onCancel

        let panel = OverridePickerPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        super.init(window: panel)

        let view = OverridePickerView(
            urls: urls,
            browsers: browsers,
            onPick: { [weak self] bundleID in self?.finish(picked: bundleID) },
            onCancel: { [weak self] in self?.finish(picked: nil) }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)
        panel.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func present() {
        if let screen = NSScreen.main, let window {
            let visible = screen.visibleFrame
            let origin = NSPoint(
                x: visible.midX - window.frame.width / 2,
                y: visible.midY - window.frame.height / 2 + visible.height * 0.1
            )
            window.setFrameOrigin(origin)
        }
        // The only path where Sluice takes focus: the chooser needs the keyboard.
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func finish(picked bundleID: String?) {
        guard !finished else { return }
        finished = true
        if let bundleID {
            onPick(bundleID)
        } else {
            onCancel()
        }
        close()
    }

    func windowWillClose(_ notification: Notification) {
        finish(picked: nil)
    }
}

/// Stays up until a browser is picked or Escape is pressed. It doesn't close when it
/// loses focus: the app the link was clicked in can take focus back right after the click.
private final class OverridePickerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
