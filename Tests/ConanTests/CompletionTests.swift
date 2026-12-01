import XCTest
@testable import ConanCore

final class CompletionTests: XCTestCase {
    // MARK: - project

    func testProjectCompletesFirstPrefixMatch() {
        let c = Completion.project(for: "co", candidates: ["alpha", "conan", "cobalt"])
        XCTAssertEqual(c, Completion(completed: "conan", remainder: "nan"))
    }

    func testProjectMatchesCaseInsensitivelyAndAcceptsCandidateCasing() {
        let c = Completion.project(for: "Co", candidates: ["conan"])
        XCTAssertEqual(c, Completion(completed: "conan", remainder: "nan"))
    }

    func testProjectNilForEmptyOrWhitespaceInput() {
        XCTAssertNil(Completion.project(for: "", candidates: ["conan"]))
        XCTAssertNil(Completion.project(for: "  ", candidates: ["  conan"]))
    }

    func testProjectNilWhenInputAlreadyEqualsCandidate() {
        // So the Tab after accepting moves focus instead of being swallowed.
        XCTAssertNil(Completion.project(for: "Conan", candidates: ["conan", "conan-site"]))
    }

    func testProjectNilWhenNothingMatches() {
        XCTAssertNil(Completion.project(for: "zz", candidates: ["conan"]))
    }

    func testProjectDoesNotMatchInsideAName() {
        XCTAssertNil(Completion.project(for: "nan", candidates: ["conan"]))
    }

    // MARK: - tags

    func testTagsCompletesTheLastToken() {
        let c = Completion.tags(for: "review mee", candidates: ["meeting"])
        XCTAssertEqual(c, Completion(completed: "review meeting", remainder: "ting"))
    }

    func testTagsKeepsLeadingPlus() {
        let c = Completion.tags(for: "+mee", candidates: ["meeting"])
        XCTAssertEqual(c, Completion(completed: "+meeting", remainder: "ting"))
    }

    func testTagsUsesTheSameSeparatorsAsParse() {
        XCTAssertEqual(Completion.tags(for: "a,mee", candidates: ["meeting"])?.completed, "a,meeting")
        XCTAssertEqual(Completion.tags(for: "a\tmee", candidates: ["meeting"])?.completed, "a\tmeeting")
    }

    func testTagsNilWhenInputEndsWithSeparatorOrIsEmpty() {
        XCTAssertNil(Completion.tags(for: "", candidates: ["meeting"]))
        XCTAssertNil(Completion.tags(for: "review ", candidates: ["meeting"]))
        XCTAssertNil(Completion.tags(for: "review,", candidates: ["meeting"]))
        XCTAssertNil(Completion.tags(for: "+", candidates: ["meeting"]))
    }

    func testTagsSkipsTagsAlreadyInTheField() {
        let c = Completion.tags(for: "meeting mee", candidates: ["meeting", "meetup"])
        XCTAssertEqual(c?.completed, "meeting meetup")
    }

    func testTagsNilWhenTokenAlreadyEqualsCandidate() {
        XCTAssertNil(Completion.tags(for: "Meeting", candidates: ["meeting", "meetings"]))
    }

    func testTagsMatchesCaseInsensitivelyAndAcceptsCandidateCasing() {
        XCTAssertEqual(Completion.tags(for: "MEE", candidates: ["meeting"]),
                       Completion(completed: "meeting", remainder: "ting"))
    }

    // MARK: - candidate order

    func testProjectCandidatesRecentFirstThenAllWithoutDuplicates() {
        let recent = [ProjectTags(project: "b", tags: ["x"]), ProjectTags(project: "a", tags: []),
                      ProjectTags(project: "b", tags: [])]
        XCTAssertEqual(Completion.projectCandidates(recent: recent, all: ["a", "b", "c"]), ["b", "a", "c"])
    }

    func testTagCandidatesPreferTagsUsedWithTheProject() {
        let recent = [ProjectTags(project: "other", tags: ["mail"]),
                      ProjectTags(project: "conan", tags: ["meeting", "review"]),
                      ProjectTags(project: "other", tags: ["meetup", "review"])]
        XCTAssertEqual(Completion.tagCandidates(recent: recent, project: "conan"),
                       ["meeting", "review", "mail", "meetup"])
    }

    func testTagCandidatesMatchTheProjectCaseInsensitively() {
        let recent = [ProjectTags(project: "other", tags: ["mail"]),
                      ProjectTags(project: "conan", tags: ["meeting"])]
        XCTAssertEqual(Completion.tagCandidates(recent: recent, project: "Conan"), ["meeting", "mail"])
    }

    // MARK: - from session history

    func testProjectFromHistoryPrefersRecentOverAlphabetical() {
        let recent = [ProjectTags(project: "cobalt", tags: [])]
        XCTAssertEqual(Completion.project(for: "co", recent: recent, all: ["conan", "cobalt"])?.completed, "cobalt")
    }

    func testTagsFromHistoryPreferTagsOfTheTypedProject() {
        let recent = [ProjectTags(project: "other", tags: ["meetup"]),
                      ProjectTags(project: "conan", tags: ["meeting"])]
        XCTAssertEqual(Completion.tags(for: "mee", recent: recent, project: "conan")?.completed, "meeting")
    }

    func testTagsSkipRepeatedPlusSigns() {
        XCTAssertEqual(Completion.tags(for: "++mee", candidates: ["meeting"])?.completed, "++meeting")
    }
}
