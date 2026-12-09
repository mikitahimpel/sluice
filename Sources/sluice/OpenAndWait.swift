import Foundation
import SluiceSystem

/// Opens a link and waits for the browser to accept it. A CLI that returned at once
/// would exit before Launch Services reports a failure.
enum OpenAndWait {
    /// Long enough for a browser that isn't running yet to launch.
    private static let launchTimeout: TimeInterval = 15

    static func open(_ url: URL, with browserBundleID: String, chromeProfile: String?) throws {
        let finished = DispatchSemaphore(value: 0)
        let outcome = LaunchOutcome()
        try URLOpener().open([url], with: browserBundleID, chromeProfile: chromeProfile) { error in
            outcome.error = error
            finished.signal()
        }
        guard finished.wait(timeout: .now() + launchTimeout) == .success else {
            throw URLOpener.URLOpenerError.openFailed(
                bundleID: browserBundleID,
                underlying: CocoaError(.executableLoad)
            )
        }
        if let error = outcome.error {
            throw URLOpener.URLOpenerError.openFailed(bundleID: browserBundleID, underlying: error)
        }
    }

    private final class LaunchOutcome: @unchecked Sendable {
        var error: Error?
    }
}
