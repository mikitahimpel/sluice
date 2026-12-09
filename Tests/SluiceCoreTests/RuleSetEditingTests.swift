import XCTest
@testable import SluiceCore

final class RuleSetEditingTests: XCTestCase {
    private func makeSet() -> RuleSet {
        RuleSet(defaultBrowser: "com.apple.Safari", rules: [
            Rule(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000001")!, match: .urlHost(glob: "a.com"), target: "x"),
            Rule(id: UUID(uuidString: "BBBBBBBB-0000-0000-0000-000000000002")!, match: .urlHost(glob: "b.com"), target: "x"),
            Rule(id: UUID(uuidString: "BBBBCCCC-0000-0000-0000-000000000003")!, match: .urlHost(glob: "c.com"), target: "x"),
        ])
    }

    private func globs(_ set: RuleSet) -> [String] {
        set.rules.map {
            if case .urlHost(let glob) = $0.match { return glob }
            return "?"
        }
    }

    func testIndexByPosition() throws {
        XCTAssertEqual(try makeSet().indexOfRule("2"), 1)
    }

    func testIndexByIDPrefix() throws {
        XCTAssertEqual(try makeSet().indexOfRule("aaaa"), 0)
    }

    func testAmbiguousIDPrefix() {
        XCTAssertThrowsError(try makeSet().indexOfRule("bbbb")) { error in
            XCTAssertEqual(error as? RuleSetEditError, .ambiguousRule("bbbb"))
        }
    }

    func testPositionOutOfRange() {
        XCTAssertThrowsError(try makeSet().indexOfRule("4")) { error in
            XCTAssertEqual(error as? RuleSetEditError, .indexOutOfRange(4, count: 3))
        }
    }

    func testInsertAtPosition() throws {
        var set = makeSet()
        try set.insertRule(Rule(match: .urlHost(glob: "z.com"), target: "x"), atPosition: 1)
        XCTAssertEqual(globs(set), ["z.com", "a.com", "b.com", "c.com"])
    }

    func testMoveRuleToPosition() throws {
        var set = makeSet()
        try set.moveRule(id: set.rules[2].id, toPosition: 1)
        XCTAssertEqual(globs(set), ["c.com", "a.com", "b.com"])
    }

    func testMoveRulesWithListOffsets() {
        var set = makeSet()
        set.moveRules(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(globs(set), ["b.com", "c.com", "a.com"])
    }
}
