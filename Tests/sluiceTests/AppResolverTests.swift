import XCTest
import SluiceSystem
@testable import sluice

final class AppResolverTests: XCTestCase {
    private let browsers = [
        AppInfo(bundleID: "com.google.Chrome", displayName: "Google Chrome", bundleURL: URL(fileURLWithPath: "/a")),
        AppInfo(bundleID: "com.google.Chrome.canary", displayName: "Google Chrome Canary", bundleURL: URL(fileURLWithPath: "/b")),
        AppInfo(bundleID: "com.apple.Safari", displayName: "Safari", bundleURL: URL(fileURLWithPath: "/c")),
    ]

    func testExactBundleIDWins() throws {
        let app = try AppResolver.resolve("com.google.chrome", in: browsers, kind: "browser")
        XCTAssertEqual(app.bundleID, "com.google.Chrome")
    }

    func testExactNameWinsOverPartialMatches() throws {
        let app = try AppResolver.resolve("google chrome", in: browsers, kind: "browser")
        XCTAssertEqual(app.bundleID, "com.google.Chrome")
    }

    func testSinglePartialMatch() throws {
        let app = try AppResolver.resolve("saf", in: browsers, kind: "browser")
        XCTAssertEqual(app.bundleID, "com.apple.Safari")
    }

    func testSeveralPartialMatchesAreAmbiguous() {
        XCTAssertThrowsError(try AppResolver.resolve("chrome", in: browsers, kind: "browser")) { error in
            guard case ResolveError.ambiguous = error else {
                return XCTFail("expected ambiguous, got \(error)")
            }
        }
    }

    func testUnknownNameIsNotFound() {
        XCTAssertThrowsError(try AppResolver.resolve("lynx", in: browsers, kind: "browser")) { error in
            guard case ResolveError.notFound = error else {
                return XCTFail("expected notFound, got \(error)")
            }
        }
    }
}
