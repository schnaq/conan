import XCTest
@testable import ConanCore

final class QuickAddHistoryTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func combo(_ project: String, _ tags: [String] = []) -> ProjectTags {
        ProjectTags(project: project, tags: tags)
    }

    private func setup(_ project: String, _ tags: [String] = [], sides: [SessionSetup.Side] = []) -> SessionSetup {
        SessionSetup(mainProject: project, mainTags: tags, sides: sides)
    }

    // MARK: - entries

    func testIdleListsResumeFirstThenRecentCombos() {
        let entries = QuickAddHistory.entries(
            recent: [combo("a"), combo("b", ["x"])],
            lastSetup: setup("c", sides: [.init(name: "s", percent: 0.1)]),
            main: nil, limit: 5)
        XCTAssertEqual(entries, [.resume(setup("c", sides: [.init(name: "s", percent: 0.1)])),
                                 .combo(combo("a")), .combo(combo("b", ["x"]))])
    }

    func testIdleDropsTheComboTheResumeEntryCovers() {
        let entries = QuickAddHistory.entries(
            recent: [combo("a", ["x"]), combo("b")], lastSetup: setup("a", ["x"]), main: nil, limit: 5)
        XCTAssertEqual(entries, [.resume(setup("a", ["x"])), .combo(combo("b"))])
    }

    func testWhileRunningThereIsNoResumeAndTheRunningComboIsLeftOut() {
        let entries = QuickAddHistory.entries(
            recent: [combo("a", ["x", "y"]), combo("a"), combo("b")],
            lastSetup: setup("z"),
            main: MainSession(project: "a", start: t0, tags: ["y", "x"]), limit: 5)
        XCTAssertEqual(entries, [.combo(combo("a")), .combo(combo("b"))])
    }

    func testEntriesAreCappedAtTheLimit() {
        let entries = QuickAddHistory.entries(
            recent: [combo("a"), combo("b"), combo("c")], lastSetup: setup("z"), main: nil, limit: 3)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries.last, .combo(combo("b")))
    }

    func testNoHistoryMeansNoEntries() {
        XCTAssertEqual(QuickAddHistory.entries(recent: [], lastSetup: nil, main: nil, limit: 5), [])
    }

    // MARK: - step

    private let rows = ["a", "b", "c"]

    func testDownFromTheInputLineSelectsTheFirstRow() {
        XCTAssertEqual(QuickAddHistory.step(nil, by: 1, in: rows), "a")
    }

    func testDownStopsAtTheLastRow() {
        XCTAssertEqual(QuickAddHistory.step("b", by: 1, in: rows), "c")
        XCTAssertEqual(QuickAddHistory.step("c", by: 1, in: rows), "c")
    }

    func testUpFromTheFirstRowReturnsToTheInputLine() {
        XCTAssertEqual(QuickAddHistory.step("a", by: -1, in: rows), nil)
        XCTAssertEqual(QuickAddHistory.step(nil, by: -1, in: rows), nil)
        XCTAssertEqual(QuickAddHistory.step("c", by: -1, in: rows), "b")
    }

    func testWithoutRowsNothingIsSelected() {
        XCTAssertEqual(QuickAddHistory.step(nil, by: 1, in: []), nil)
    }

    func testSelectionFollowsTheRowWhenTheListReorders() {
        // The highlight is the row's id, so a refresh that moves "b" keeps it on "b".
        XCTAssertEqual(QuickAddHistory.step("b", by: 1, in: ["b", "a", "c"]), "a")
    }

    func testARowThatVanishedStartsOverFromTheInputLine() {
        XCTAssertEqual(QuickAddHistory.step("gone", by: 1, in: rows), "a")
    }

    // MARK: - plan

    func testResumeEntryPlansResumeAll() {
        let entry = QuickAddHistoryEntry.resume(setup("a", sides: [.init(name: "s", percent: 0.1)]))
        XCTAssertEqual(QuickAdd.plan(entry, main: nil, sides: []), .resumeAll(main: "a", sideCount: 1))
    }

    func testResumeEntryWhileRunningIsInvalid() {
        let entry = QuickAddHistoryEntry.resume(setup("a"))
        XCTAssertEqual(QuickAdd.plan(entry, main: MainSession(project: "b", start: t0), sides: []),
                       .invalid(.resumeWhileRunning))
    }

    func testComboEntryStartsWhenIdle() {
        XCTAssertEqual(QuickAdd.plan(.combo(combo("a", ["x"])), main: nil, sides: []),
                       .start(project: "a", tags: ["x"]))
    }

    func testComboEntrySwitchesAndKeepsSidesWhileRunning() {
        let sides = [SideProject(name: "docs", percent: 0.1, intervalStart: t0)]
        XCTAssertEqual(QuickAdd.plan(.combo(combo("b")), main: MainSession(project: "a", start: t0), sides: sides),
                       .switchMain(from: "a", to: "b", tags: [], keptSides: 1, promotesSide: false))
    }

    func testComboEntryKeepsNamesThatLookLikeQuickAddSyntax() {
        // Not round-tripped through the parser: "-", "#" and "NN%" stay part of the name.
        XCTAssertEqual(QuickAdd.plan(.combo(combo("-x 10%")), main: nil, sides: []),
                       .start(project: "-x 10%", tags: []))
    }
}
