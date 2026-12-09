import XCTest
@testable import SluiceCore

final class RuleSetDecoderTests: XCTestCase {
    func testBareArrayInCodeFenceWithoutIDs() throws {
        let raw = """
        ```json
        [{ "match": { "type": "urlHost", "glob": "*.figma.com" }, "target": "com.figma.Desktop" }]
        ```
        """
        let set = try RuleSetDecoder.decode(raw, fallbackDefault: "com.apple.Safari")
        XCTAssertEqual(set.defaultBrowser, "com.apple.Safari")
        XCTAssertEqual(set.rules.count, 1)
        XCTAssertTrue(set.rules[0].enabled)
        XCTAssertEqual(set.rules[0].match, .urlHost(glob: "*.figma.com"))
    }

    func testPartialObjectKeepsItsDefaultBrowser() throws {
        let raw = """
        { "defaultBrowser": "org.mozilla.firefox", "rules": [] }
        """
        let set = try RuleSetDecoder.decode(raw, fallbackDefault: "com.apple.Safari")
        XCTAssertEqual(set.defaultBrowser, "org.mozilla.firefox")
    }

    func testRejectsOtherVersions() {
        let raw = #"{ "version": 2, "rules": [] }"#
        XCTAssertThrowsError(try RuleSetDecoder.decode(raw, fallbackDefault: "x")) { error in
            XCTAssertEqual(error as? RuleSetDecodeError, .invalidVersion(2))
        }
    }

    func testRejectsText() {
        XCTAssertThrowsError(try RuleSetDecoder.decode("hello", fallbackDefault: "x")) { error in
            XCTAssertEqual(error as? RuleSetDecodeError, .notJSON)
        }
    }

    func testNamesTheMissingField() {
        let raw = #"[{ "match": { "type": "urlHost", "glob": "a.com" } }]"#
        XCTAssertThrowsError(try RuleSetDecoder.decode(raw, fallbackDefault: "x")) { error in
            guard case .message(let text) = error as? RuleSetDecodeError else {
                return XCTFail("expected a message, got \(error)")
            }
            XCTAssertTrue(text.contains("target"), text)
        }
    }
}
