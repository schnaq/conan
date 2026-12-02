import XCTest
@testable import ConanCore

final class QuickAddTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func main(_ project: String, _ tags: [String] = []) -> MainSession {
        MainSession(project: project, start: t0, tags: tags)
    }

    private func side(_ name: String, _ percent: Double, _ tags: [String] = []) -> SideProject {
        SideProject(name: name, percent: percent, intervalStart: t0, tags: tags)
    }

    // MARK: - parse

    func testParsesProjectAndMultipleTags() {
        XCTAssertEqual(QuickAdd.parse("website +design +client +q4"),
                       .success(QuickAddInput(project: "website", tags: ["design", "client", "q4"], percent: nil)))
    }

    func testParsesTokensInAnyOrder() {
        XCTAssertEqual(QuickAdd.parse("+writing 15% docs"),
                       .success(QuickAddInput(project: "docs", tags: ["writing"], percent: 0.15)))
    }

    func testProjectNameMayContainSpaces() {
        XCTAssertEqual(QuickAdd.parse("  client work   +call "),
                       .success(QuickAddInput(project: "client work", tags: ["call"], percent: nil)))
    }

    func testHashTagsAreTagsLikePlusTags() {
        XCTAssertEqual(QuickAdd.parse("conan #nichtabrechnen +review"),
                       .success(QuickAddInput(project: "conan", tags: ["nichtabrechnen", "review"], percent: nil)))
    }

    func testDuplicateTagsAreDropped() {
        XCTAssertEqual(QuickAdd.parse("acme +review +review"),
                       .success(QuickAddInput(project: "acme", tags: ["review"], percent: nil)))
    }

    func testMissingProjectIsAnError() {
        XCTAssertEqual(QuickAdd.parse(""), .failure(.missingProject))
        XCTAssertEqual(QuickAdd.parse("+design 10%"), .failure(.missingProject))
    }

    func testTwoPercentagesAreAnError() {
        XCTAssertEqual(QuickAdd.parse("docs 10% 20%"), .failure(.multiplePercents))
    }

    func testPercentOutsideOneToHundredIsAnError() {
        XCTAssertEqual(QuickAdd.parse("docs 0%"), .failure(.percentOutOfRange))
        XCTAssertEqual(QuickAdd.parse("docs 101%"), .failure(.percentOutOfRange))
        XCTAssertEqual(QuickAdd.parse("docs 100%"),
                       .success(QuickAddInput(project: "docs", tags: [], percent: 1.0)))
    }

    func testNonNumericPercentIsPartOfTheProjectName() {
        XCTAssertEqual(QuickAdd.parse("50/50%"),
                       .success(QuickAddInput(project: "50/50%", tags: [], percent: nil)))
    }

    // MARK: - plan: main project

    func testStartsMainWhenIdle() {
        XCTAssertEqual(QuickAdd.plan("acme +review", main: nil, sides: []),
                       .start(project: "acme", tags: ["review"]))
    }

    func testSwitchesFromADifferentMainAndCountsKeptSides() {
        let plan = QuickAdd.plan("website", main: main("acme"), sides: [side("docs", 0.1), side("infra", 0.1)])
        XCTAssertEqual(plan, .switchMain(from: "acme", to: "website", tags: [], keptSides: 2, promotesSide: false))
    }

    func testSameMainWithDifferentTagsSwitches() {
        let plan = QuickAdd.plan("acme +meeting", main: main("acme", ["review"]), sides: [])
        XCTAssertEqual(plan, .switchMain(from: "acme", to: "acme", tags: ["meeting"], keptSides: 0, promotesSide: false))
    }

    func testSameMainWithSameTagsInAnyOrderIsAlreadyTracking() {
        let plan = QuickAdd.plan("acme +b +a", main: main("acme", ["a", "b"]), sides: [])
        XCTAssertEqual(plan, .invalid(.alreadyTracking))
    }

    func testPromotingARunningSideToMainSaysSo() {
        let plan = QuickAdd.plan("docs", main: main("acme"), sides: [side("docs", 0.1), side("infra", 0.1)])
        XCTAssertEqual(plan, .switchMain(from: "acme", to: "docs", tags: [], keptSides: 1, promotesSide: true))
    }

    // MARK: - plan: side projects

    func testAddsSideWhileMainRuns() {
        let plan = QuickAdd.plan("docs 15% +writing", main: main("acme"), sides: [])
        XCTAssertEqual(plan, .addSide(name: "docs", percent: 0.15, tags: ["writing"]))
    }

    func testSideNeedsARunningMain() {
        XCTAssertEqual(QuickAdd.plan("docs 15%", main: nil, sides: []), .invalid(.needsMain))
    }

    func testSideCannotBeTheMainProject() {
        XCTAssertEqual(QuickAdd.plan("acme 15%", main: main("acme"), sides: []), .invalid(.sameAsMain))
    }

    func testRunningSideWithNewPercentIsUpdatedNotDuplicated() {
        let docs = side("docs", 0.15, ["writing"])
        let plan = QuickAdd.plan("docs 20% +writing", main: main("acme"), sides: [docs])
        XCTAssertEqual(plan, .updateSide(id: docs.id, name: "docs", fromPercent: 0.15, percent: 0.20, tags: ["writing"]))
    }

    func testRunningSideWithNewTagsIsUpdated() {
        let docs = side("docs", 0.15, ["writing"])
        let plan = QuickAdd.plan("docs 15% +review", main: main("acme"), sides: [docs])
        XCTAssertEqual(plan, .updateSide(id: docs.id, name: "docs", fromPercent: 0.15, percent: 0.15, tags: ["review"]))
    }

    func testRunningSideUnchangedIsAlreadyTracking() {
        let plan = QuickAdd.plan("docs 15% +writing", main: main("acme"), sides: [side("docs", 0.15, ["writing"])])
        XCTAssertEqual(plan, .invalid(.alreadyTracking))
    }

    func testParseErrorsBecomeInvalidPlans() {
        XCTAssertEqual(QuickAdd.plan("docs 5% 6%", main: main("acme"), sides: []), .invalid(.multiplePercents))
    }

    // MARK: - plan: stopping

    func testDashSideNameStopsThatSide() {
        let docs = side("docs", 0.15)
        let plan = QuickAdd.plan("-docs", main: main("acme"), sides: [docs, side("infra", 0.1)])
        XCTAssertEqual(plan, .stopSide(id: docs.id, name: "docs"))
    }

    func testDashMainNameStopsAll() {
        let plan = QuickAdd.plan("-acme", main: main("acme"), sides: [side("docs", 0.15)])
        XCTAssertEqual(plan, .stopAll(main: "acme", sideCount: 1))
    }

    func testBareDashStopsAll() {
        XCTAssertEqual(QuickAdd.plan("  - ", main: main("acme"), sides: []), .stopAll(main: "acme", sideCount: 0))
    }

    func testStopNameMayContainSpaces() {
        let work = side("client work", 0.1)
        XCTAssertEqual(QuickAdd.plan("- client work", main: main("acme"), sides: [work]),
                       .stopSide(id: work.id, name: "client work"))
    }

    func testStoppingSomethingNotRunningIsInvalid() {
        XCTAssertEqual(QuickAdd.plan("-foo", main: main("acme"), sides: []), .invalid(.notRunning("foo")))
    }

    func testStoppingWhileIdleIsInvalid() {
        XCTAssertEqual(QuickAdd.plan("-", main: nil, sides: []), .invalid(.nothingToStop))
        XCTAssertEqual(QuickAdd.plan("-acme", main: nil, sides: []), .invalid(.nothingToStop))
    }

    func testStopMatchesRunningNamesInAnyCase() {
        let docs = side("docs", 0.15)
        XCTAssertEqual(QuickAdd.plan("-Docs", main: main("acme"), sides: [docs]), .stopSide(id: docs.id, name: "docs"))
        XCTAssertEqual(QuickAdd.plan("-ACME", main: main("acme"), sides: [docs]), .stopAll(main: "acme", sideCount: 1))
    }

    func testSideNamedLikeMainInAnotherCaseIsInvalid() {
        XCTAssertEqual(QuickAdd.plan("Acme 10%", main: main("acme"), sides: []), .invalid(.sameAsMain))
    }

    func testSideMatchesRunningSideInAnotherCase() {
        let docs = side("docs", 0.15)
        XCTAssertEqual(QuickAdd.plan("Docs 20%", main: main("acme"), sides: [docs]),
                       .updateSide(id: docs.id, name: "docs", fromPercent: 0.15, percent: 0.2, tags: []))
    }

    func testStopIgnoresTagsAfterTheName() {
        let docs = side("docs", 0.15, ["writing"])
        XCTAssertEqual(QuickAdd.plan("-conan #nichtabrechnen", main: main("conan", ["nichtabrechnen"]), sides: [docs]),
                       .stopAll(main: "conan", sideCount: 1))
        XCTAssertEqual(QuickAdd.plan("-docs +writing", main: main("conan"), sides: [docs]),
                       .stopSide(id: docs.id, name: "docs"))
    }

    func testStopAllSummaryCountsSides() {
        XCTAssertEqual(QuickAdd.stopAllSummary(main: "acme", sideCount: 0), "acme")
        XCTAssertEqual(QuickAdd.stopAllSummary(main: "acme", sideCount: 1), "acme + 1 side project")
        XCTAssertEqual(QuickAdd.stopAllSummary(main: "acme", sideCount: 2), "acme + 2 side projects")
    }

    // MARK: - completion

    func testCompletesProjectWhileTypingTheName() {
        let c = Completion.quickAdd(for: "web", recent: [], all: ["website"], running: [])
        XCTAssertEqual(c, Completion(completed: "website", remainder: "site"))
    }

    func testCompletesTheTagBeingTyped() {
        let recent = [ProjectTags(project: "website", tags: ["design"])]
        let c = Completion.quickAdd(for: "website +client +des", recent: recent, all: [], running: [])
        XCTAssertEqual(c, Completion(completed: "website +client +design", remainder: "ign"))
    }

    func testNoProjectCompletionOnceTagsOrPercentFollow() {
        XCTAssertNil(Completion.quickAdd(for: "+design web", recent: [], all: ["website"], running: []))
        XCTAssertNil(Completion.quickAdd(for: "15% web", recent: [], all: ["website"], running: []))
    }

    func testCompletesTheHashTagBeingTyped() {
        let recent = [ProjectTags(project: "conan", tags: ["nichtabrechnen"])]
        let c = Completion.quickAdd(for: "conan #nicht", recent: recent, all: [], running: [])
        XCTAssertEqual(c, Completion(completed: "conan #nichtabrechnen", remainder: "abrechnen"))
    }

    func testCompletesOnlyRunningNamesAfterADash() {
        let c = Completion.quickAdd(for: "-d", recent: [], all: ["design-system"], running: ["acme", "docs"])
        XCTAssertEqual(c, Completion(completed: "-docs", remainder: "ocs"))
        XCTAssertNil(Completion.quickAdd(for: "-", recent: [], all: [], running: ["docs"]))
    }

    func testCompletesRunningNameAfterDashAndSpace() {
        let c = Completion.quickAdd(for: "- do", recent: [], all: [], running: ["docs"])
        XCTAssertEqual(c, Completion(completed: "- docs", remainder: "cs"))
    }
}

@MainActor
final class SessionStoreUpdateSideTests: XCTestCase {
    func testUpdateSideClosesTheOldIntervalAndKeepsThePosition() throws {
        var now = Date(timeIntervalSince1970: 1_000_000)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = SessionStore(watson: nil, stateURL: url, clock: { now })
        store.startMain(project: "acme")
        store.addSide(project: "docs", percent: 0.1, tags: ["writing"])
        store.addSide(project: "infra", percent: 0.1)
        let docs = try XCTUnwrap(store.sideProjects.first)

        now = now.addingTimeInterval(600)
        store.updateSide(docs.id, percent: 0.2, tags: ["review"])

        XCTAssertEqual(store.sideProjects.map(\.name), ["docs", "infra"])
        let updated = store.sideProjects[0]
        XCTAssertEqual(updated.id, docs.id)
        XCTAssertEqual(updated.percent, 0.2)
        XCTAssertEqual(updated.tags, ["review"])
        XCTAssertEqual(updated.intervalStart, now)
    }
}
