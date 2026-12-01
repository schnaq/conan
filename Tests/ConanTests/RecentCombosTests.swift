import XCTest
@testable import ConanCore

final class RecentCombosTests: XCTestCase {
    private func frame(_ project: String, _ tags: [String], _ start: String) -> WatsonLogFrame {
        WatsonLogFrame(project: project, tags: tags, start: start)
    }

    func testDistinctMostRecentFirst() {
        let frames = [
            frame("a", [],          "2026-06-20T09:00:00+02:00"),
            frame("a", ["x"],       "2026-06-21T09:00:00+02:00"),
            frame("b", ["y", "z"],  "2026-06-22T09:00:00+02:00"),
            frame("a", ["x"],       "2026-06-23T09:00:00+02:00"),   // dup of a+x, newer
        ]
        let combos = RecentCombos.from(frames)
        XCTAssertEqual(combos.map(\.display), ["a +x", "b +y +z", "a"])
    }

    func testTagsSortedForStableDedupAndDisplay() {
        let frames = [frame("p", ["zeta", "alpha"], "2026-06-23T09:00:00+02:00")]
        let combos = RecentCombos.from(frames)
        XCTAssertEqual(combos.first?.tags, ["alpha", "zeta"])
        XCTAssertEqual(combos.first?.display, "p +alpha +zeta")
    }

    func testUntaggedDisplaysAsBareName() {
        let combos = RecentCombos.from([frame("solo", [], "2026-06-23T09:00:00+02:00")])
        XCTAssertEqual(combos.first?.display, "solo")
    }

    func testRespectsLimit() {
        let frames = (0..<20).map { frame("p\($0)", [], "2026-06-\(String(format: "%02d", 1 + $0))T09:00:00+02:00") }
        XCTAssertEqual(RecentCombos.from(frames, limit: 5).count, 5)
    }

    func testSkipsSideProjectFrames() {
        let frames = [
            frame("main", ["review"],             "2026-06-23T09:00:00+02:00"),
            frame("side", [Accrual.sideTag],      "2026-06-23T09:05:00+02:00"),
            frame("side", ["x", Accrual.sideTag], "2026-06-23T09:06:00+02:00"),
        ]
        XCTAssertEqual(RecentCombos.from(frames).map(\.display), ["main +review"])
    }

    func testResumedComboIsDroppedWhenSetupHasNoSides() {
        let combos = [ProjectTags(project: "a", tags: ["x", "y"]), ProjectTags(project: "b", tags: [])]
        let setup = SessionSetup(mainProject: "a", mainTags: ["y", "x"], sides: [])
        XCTAssertEqual(RecentCombos.excludingResumed(combos, setup: setup).map(\.project), ["b"])
    }

    func testResumedComboStaysWhenSetupHasSides() {
        // Resuming restarts the sides too, so starting the project alone is a different action.
        let combos = [ProjectTags(project: "a", tags: []), ProjectTags(project: "b", tags: [])]
        let setup = SessionSetup(mainProject: "a", mainTags: [], sides: [.init(name: "s", percent: 0.1)])
        XCTAssertEqual(RecentCombos.excludingResumed(combos, setup: setup), combos)
    }

    func testNothingIsDroppedWithoutSetup() {
        let combos = [ProjectTags(project: "a", tags: [])]
        XCTAssertEqual(RecentCombos.excludingResumed(combos, setup: nil), combos)
    }

    func testHashtagDisplay() {
        XCTAssertEqual(ProjectTags(project: "a", tags: ["x", "y"]).hashtagDisplay, "a #x #y")
        XCTAssertEqual(ProjectTags(project: "a", tags: []).hashtagDisplay, "a")
    }

    func testResumeSummary() {
        let side = SessionSetup.Side(name: "s", percent: 0.1)
        XCTAssertEqual(SessionSetup(mainProject: "a", mainTags: [], sides: []).resumeSummary, "Resume last session")
        XCTAssertEqual(SessionSetup(mainProject: "a", mainTags: ["y", "x"], sides: []).resumeSummary, "Resume · #x #y")
        XCTAssertEqual(SessionSetup(mainProject: "a", mainTags: [], sides: [side]).resumeSummary, "Resume · + 1 side")
        XCTAssertEqual(SessionSetup(mainProject: "a", mainTags: ["x"], sides: [side, side]).resumeSummary, "Resume · #x + 2 sides")
    }

    func testDecodesLogFrameIgnoringExtraKeys() throws {
        let json = """
        [{"id":"abc","project":"bechtle","start":"2026-06-22T08:53:37+02:00","stop":"2026-06-22T09:57:22+02:00","tags":["meeting","review"]}]
        """
        let frames = try JSONDecoder().decode([WatsonLogFrame].self, from: Data(json.utf8))
        XCTAssertEqual(frames.count, 1)
        XCTAssertEqual(frames[0].project, "bechtle")
        XCTAssertEqual(frames[0].tags, ["meeting", "review"])
        XCTAssertEqual(frames[0].start, "2026-06-22T08:53:37+02:00")
    }
}
