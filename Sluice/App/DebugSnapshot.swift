#if DEBUG
import AppKit

/// Debug builds only: `sluice://snapshot?path=/tmp/x.png` writes the main window, as the
/// window server composites it, to a PNG. An app may capture its own windows without
/// Screen Recording permission, so changes can be checked from a terminal.
enum DebugSnapshot {
    static let addRule = Notification.Name("SluiceDebugAddRule")
    static let aiRules = Notification.Name("SluiceDebugAIRules")

    static func path(in url: URL) -> String {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        return items?.first { $0.name == "path" }?.value ?? "/tmp/sluice.png"
    }

    /// Waits for a sheet or panel to finish appearing, then captures the top window.
    @MainActor
    static func writeLater(to path: String, includingSheet: Bool = true) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            NSLog("DebugSnapshot: windows %@", NSApp.orderedWindows.map { "\($0.className) \($0.frame)" }.description)
            write(frontWindow(includingSheet: includingSheet), to: path)
        }
    }

    /// The visible window highest on screen: a sheet's parent, or the ⌥-click panel.
    @MainActor
    static func frontWindow(includingSheet: Bool = true) -> NSWindow? {
        let top = NSApp.windows
            .filter { $0.isVisible && $0.frame.width > 100 }
            .max { $0.level.rawValue < $1.level.rawValue }
        guard includingSheet else { return top }
        return top?.attachedSheet ?? top
    }
    private typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?

    @MainActor
    static func write(_ window: NSWindow?, to path: String) {
        guard let window, let image = capture(windowNumber: window.windowNumber) else {
            NSLog("DebugSnapshot: capture failed")
            return
        }
        let rep = NSBitmapImageRep(cgImage: image)
        let data = rep.representation(using: .png, properties: [:])
        try? data?.write(to: URL(fileURLWithPath: path))
    }

    /// `CGWindowListCreateImage` is unavailable to Swift since macOS 15 but still exported;
    /// ScreenCaptureKit, its replacement, asks for Screen Recording even for own windows.
    private static func capture(windowNumber: Int) -> CGImage? {
        guard let handle = dlopen(nil, RTLD_NOW),
              let symbol = dlsym(handle, "CGWindowListCreateImage") else { return nil }
        let create = unsafeBitCast(symbol, to: CreateImage.self)
        let includingWindow: UInt32 = 1 << 3
        let boundsIgnoreFraming: UInt32 = 1 << 0
        let bestResolution: UInt32 = 1 << 7
        return create(.null, includingWindow, UInt32(windowNumber), boundsIgnoreFraming | bestResolution)?
            .takeRetainedValue()
    }
}
#endif
