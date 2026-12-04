import XCTest
@testable import ConanCore

/// Serves a day and a week report that the test can swap out, as if the
/// calendar day had changed underneath a long-running Conan.
private final class SwappableReportClient: WatsonClient, @unchecked Sendable {
    private let lock = NSLock()
    private var dayReport: WatsonReport
    private var weekReport: WatsonReport

    init(dayReport: WatsonReport, weekReport: WatsonReport) {
        self.dayReport = dayReport
        self.weekReport = weekReport
    }

    func serve(dayReport: WatsonReport, weekReport: WatsonReport) {
        lock.lock(); defer { lock.unlock() }
        self.dayReport = dayReport
        self.weekReport = weekReport
    }

    func version() throws -> String { "mock" }
    func projects() throws -> [String] { [] }
    func add(_ command: WatsonAddCommand) throws {}
    func recentLog() throws -> [WatsonLogFrame] { [] }
    func runningFrame() throws -> WatsonRunningFrame? { nil }
    func setRunningFrame(_ frame: WatsonRunningFrame) throws {}
    func clearRunningFrame() throws {}
    func stopTime(project: String, startEpoch: Int) throws -> Date? { nil }

    func reportDay() throws -> WatsonReport {
        lock.lock(); defer { lock.unlock() }
        return dayReport
    }

    func reportWeek(containing reference: Date) throws -> WatsonReport {
        lock.lock(); defer { lock.unlock() }
        return weekReport
    }
}

@MainActor
final class SessionStoreDayRolloverTests: XCTestCase {
    private static let twoDays: TimeInterval = 2 * 86_400   // a new day in every time zone

    private var tempDir: URL!
    private var now = Date(timeIntervalSince1970: 1_700_000_000)

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("conan-store-rollover-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func report(seconds: TimeInterval) -> WatsonReport {
        WatsonReport(
            projects: seconds > 0 ? [.init(name: "alpha", tags: [], time: seconds)] : [],
            time: seconds,
            timespan: .init(from: "", to: "")
        )
    }

    private func waitUntil(
        _ condition: () -> Bool,
        file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("timed out waiting for condition", file: file, line: line)
    }

    /// A store that has loaded "yesterday's" reports, backed by a client that
    /// now serves empty ones.
    private func makeStoreWithLoadedReports() async throws -> SessionStore {
        let client = SwappableReportClient(dayReport: report(seconds: 3600), weekReport: report(seconds: 7200))
        let store = SessionStore(
            watson: client,
            stateURL: tempDir.appendingPathComponent("state.json"),
            clock: { self.now }
        )
        store.refreshReport()
        store.refreshWeekReport()
        try await waitUntil { store.todayReport != nil && store.weekReport != nil }
        client.serve(dayReport: report(seconds: 0), weekReport: report(seconds: 0))
        return store
    }

    func testReportsAreRefetchedWhenTheDayChanges() async throws {
        let store = try await makeStoreWithLoadedReports()

        now = now.addingTimeInterval(Self.twoDays)
        store.refreshReportsIfDayChanged()
        try await waitUntil { store.todayReport?.time == 0 && store.weekReport?.time == 0 }

        XCTAssertEqual(store.todayReport?.projects.count, 0)
        XCTAssertEqual(store.weekReport?.projects.count, 0)
    }

    func testStaleReportsAreDroppedImmediatelyWhenTheDayChanges() async throws {
        let store = try await makeStoreWithLoadedReports()

        now = now.addingTimeInterval(Self.twoDays)
        store.refreshReportsIfDayChanged()

        XCTAssertNil(store.todayReport)
        XCTAssertNil(store.weekReport)
    }

    func testReportsAreKeptWhileTheDayIsUnchanged() async throws {
        let store = try await makeStoreWithLoadedReports()

        store.refreshReportsIfDayChanged()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(store.todayReport?.time, 3600)
        XCTAssertEqual(store.weekReport?.time, 7200)
    }
}
