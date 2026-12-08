import XCTest
@testable import ConanCore

final class SidePercentMemoryTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    // MARK: - memory

    func testUsesTheProjectsOwnLastPercent() {
        let memory = SidePercentMemory()
            .recording(project: "docs", percent: 0.2)
            .recording(project: "mail", percent: 0.05)
        XCTAssertEqual(memory.percent(for: "docs"), 0.2)
    }

    func testFallsBackToTheLastUsedSidePercent() {
        let memory = SidePercentMemory()
            .recording(project: "docs", percent: 0.2)
            .recording(project: "mail", percent: 0.05)
        XCTAssertEqual(memory.percent(for: "new"), 0.05)
    }

    func testWithoutAnyHistoryUsesTheDefault() {
        XCTAssertEqual(SidePercentMemory().percent(for: "new"), SidePercentMemory.defaultPercent)
    }

    func testProjectsAreMatchedInAnyCase() {
        let memory = SidePercentMemory()
            .recording(project: "Docs", percent: 0.2)
            .recording(project: "mail", percent: 0.05)
        XCTAssertEqual(memory.percent(for: "docs"), 0.2)
    }

    func testSeedingKeepsTheLastSideAsTheMostRecent() {
        let memory = SidePercentMemory.seeded(from: [
            SessionSetup.Side(name: "docs", percent: 0.2),
            SessionSetup.Side(name: "mail", percent: 0.05),
        ])
        XCTAssertEqual(memory.percent(for: "docs"), 0.2)
        XCTAssertEqual(memory.percent(for: "new"), 0.05)
    }

    func testRecordingLeavesTheOriginalUnchanged() {
        let original = SidePercentMemory()
        _ = original.recording(project: "docs", percent: 0.2)
        XCTAssertEqual(original, SidePercentMemory())
    }

    // MARK: - plan as side

    func testComboPlansAsSideAtItsRememberedPercent() {
        let memory = SidePercentMemory().recording(project: "docs", percent: 0.2)
        let plan = QuickAdd.planAsSide(.combo(ProjectTags(project: "docs", tags: ["x"])), memory: memory,
                                       main: MainSession(project: "acme", start: t0), sides: [])
        XCTAssertEqual(plan, .addSide(name: "docs", percent: 0.2, tags: ["x"]))
    }

    func testComboAlreadyRunningAsSideIsUpdated() {
        let side = SideProject(name: "docs", percent: 0.1, intervalStart: t0)
        let memory = SidePercentMemory().recording(project: "docs", percent: 0.1)
        let plan = QuickAdd.planAsSide(.combo(ProjectTags(project: "docs", tags: ["x"])), memory: memory,
                                       main: MainSession(project: "acme", start: t0), sides: [side])
        XCTAssertEqual(plan, .updateSide(id: side.id, name: "docs", fromPercent: 0.1, percent: 0.1, tags: ["x"]))
    }

    func testComboAsSideNeedsARunningMain() {
        let plan = QuickAdd.planAsSide(.combo(ProjectTags(project: "docs", tags: [])), memory: SidePercentMemory(),
                                       main: nil, sides: [])
        XCTAssertEqual(plan, .invalid(.needsMain))
    }

    func testResumeHasNoSideVariant() {
        let entry = QuickAddHistoryEntry.resume(SessionSetup(mainProject: "a", mainTags: [], sides: []))
        XCTAssertNil(QuickAdd.planAsSide(entry, memory: SidePercentMemory(), main: nil, sides: []))
    }
}

@MainActor
final class SessionStoreSidePercentTests: XCTestCase {
    private var tempDir: URL!
    private var stateURL: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("conan-side-percent-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        stateURL = tempDir.appendingPathComponent("state.json")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func makeStore() -> SessionStore {
        SessionStore(watson: nil, stateURL: stateURL, clock: { Date(timeIntervalSince1970: 1_700_000_000) })
    }

    func testAddingAndUpdatingSidesIsRememberedAcrossLaunches() {
        let store = makeStore()
        store.startMain(project: "acme")
        store.addSide(project: "docs", percent: 0.2)
        store.addSide(project: "mail", percent: 0.05)
        store.updateSide(store.sideProjects[0].id, percent: 0.3, tags: [])
        store.stopAll()

        let relaunched = makeStore()

        XCTAssertEqual(relaunched.sidePercents.percent(for: "docs"), 0.3)
        XCTAssertEqual(relaunched.sidePercents.percent(for: "mail"), 0.05)
        XCTAssertEqual(relaunched.sidePercents.percent(for: "new"), 0.3)
    }

    func testResumeReplayIsNotRecordedAsTheLastUsedPercent() {
        let store = makeStore()
        store.startMain(project: "acme")
        store.addSide(project: "docs", percent: 0.25)
        store.addSide(project: "mail", percent: 0.05)   // last one picked
        store.stopSide(store.sideProjects[1].id)
        store.stopAll()                                 // setup: acme + docs 25%

        store.resumeAll()

        XCTAssertEqual(store.sidePercents.percent(for: "new"), 0.05)
    }

    func testTagOnlyChangesDoNotCountAsUsingThePercent() {
        let store = makeStore()
        store.startMain(project: "acme")
        store.addSide(project: "docs", percent: 0.2)
        store.addSide(project: "mail", percent: 0.05)
        store.updateSide(store.sideProjects[0].id, percent: 0.2, tags: ["review"])

        XCTAssertEqual(store.sidePercents.percent(for: "new"), 0.05)
    }

    func testOlderStateIsSeededFromTheLastSetupsSides() throws {
        let state = PersistedState(
            main: nil, sideProjects: [], lastSeen: Date(timeIntervalSince1970: 1_700_000_000),
            lastSetup: SessionSetup(mainProject: "acme", mainTags: [],
                                    sides: [.init(name: "docs", percent: 0.2), .init(name: "mail", percent: 0.05)]))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try encoder.encode(state).write(to: stateURL)

        let store = makeStore()

        XCTAssertEqual(store.sidePercents.percent(for: "docs"), 0.2)
        XCTAssertEqual(store.sidePercents.percent(for: "new"), 0.05)
    }
}
