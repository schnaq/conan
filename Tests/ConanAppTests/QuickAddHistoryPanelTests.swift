import AppKit
import SwiftUI
import XCTest
@testable import Conan
@testable import ConanCore

/// The recent-projects rows of the quick-add bar (#29): keyboard picking and
/// a panel that grows when the rows load after it opened.
@MainActor
final class QuickAddHistoryPanelTests: XCTestCase {
    private static let settleTime: TimeInterval = 0.5
    private static let downKeyCode: UInt16 = 125
    private static let upKeyCode: UInt16 = 126
    private static let returnKeyCode: UInt16 = 36

    private var stateURL: URL!

    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
        stateURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("conan-history-\(UUID().uuidString).json")
    }

    override func tearDown() {
        NSApp.windows.filter { $0 is QuickAddPanel }.forEach { $0.orderOut(nil) }
        try? FileManager.default.removeItem(at: stateURL)
        super.tearDown()
    }

    // MARK: - Keys

    func testDownAndUpWalkTheRowsAndBackToTheInputLine() {
        let monitor = installedMonitor(ids: ["a", "b"])

        XCTAssertTrue(monitor.handle(key(Self.downKeyCode), isComposing: false))
        XCTAssertTrue(monitor.handle(key(Self.downKeyCode), isComposing: false))
        XCTAssertFalse(monitor.handle(key(Self.downKeyCode), isComposing: false), "bottom: the field gets it")
        XCTAssertTrue(monitor.handle(key(Self.upKeyCode), isComposing: false))
        XCTAssertTrue(monitor.handle(key(Self.upKeyCode), isComposing: false))

        XCTAssertNil(selectionBox.value)
    }

    func testArrowsGoToTheInputMethodWhileItIsComposing() {
        let monitor = installedMonitor(ids: ["a"])

        XCTAssertFalse(monitor.handle(key(Self.downKeyCode), isComposing: true))
        XCTAssertNil(selectionBox.value)
    }

    func testCommandReturnActsOnTheHighlightedRow() {
        var picked: String?
        let monitor = installedMonitor(ids: ["a", "b"]) { picked = $0 }

        _ = monitor.handle(key(Self.downKeyCode), isComposing: false)

        XCTAssertTrue(monitor.handle(key(Self.returnKeyCode, [.command]), isComposing: false))
        XCTAssertEqual(picked, "a")
    }

    func testCommandReturnWithoutAHighlightedRowIsLeftToTheField() {
        var picked: String?
        let monitor = installedMonitor(ids: ["a"]) { picked = $0 }

        XCTAssertFalse(monitor.handle(key(Self.returnKeyCode, [.command]), isComposing: false))
        XCTAssertNil(picked)
    }

    // MARK: - Panel size

    func testPanelGrowsWhenRecentProjectsLoadAfterItOpened() {
        let store = SessionStore(watson: RecentLogWatson(), stateURL: stateURL)
        let controller = QuickAddController(store: store, ticker: Ticker())

        controller.toggle()   // opens with no rows yet; loading them is async
        guard let panel = NSApp.windows.first(where: { $0 is QuickAddPanel }) else {
            return XCTFail("quick-add panel didn't open")
        }
        let openedHeight = panel.frame.height
        let openedTop = panel.frame.maxY
        RunLoop.main.run(until: Date().addingTimeInterval(Self.settleTime))

        XCTAssertFalse(store.recentCombos.isEmpty, "rows should have loaded")
        XCTAssertGreaterThan(panel.frame.height, openedHeight)
        XCTAssertEqual(panel.frame.maxY, openedTop, accuracy: 0.5, "the input line must not jump")
        XCTAssertEqual(panel.frame.height, panel.contentView?.fittingSize.height ?? 0, accuracy: 0.5)
    }

    // MARK: - Helpers

    private let selectionBox = Box<String?>(nil)

    private func installedMonitor(ids: [String],
                                  onCommandReturn: @escaping (String) -> Void = { _ in }) -> HistoryKeyMonitor {
        let box = selectionBox
        let monitor = HistoryKeyMonitor()
        monitor.install(selection: Binding(get: { box.value }, set: { box.value = $0 }),
                        rowIDs: { ids }, onCommandReturn: onCommandReturn)
        addTeardownBlock { monitor.remove() }
        return monitor
    }

    private func key(_ code: UInt16, _ modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                         windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
                         isARepeat: false, keyCode: code)!
    }
}

private final class Box<Value> {
    var value: Value
    init(_ value: Value) { self.value = value }
}

/// Serves a short history; everything else is empty.
private final class RecentLogWatson: WatsonClient, @unchecked Sendable {
    private static let emptyReport = WatsonReport(projects: [], time: 0, timespan: .init(from: "", to: ""))

    func version() throws -> String { "mock" }
    func projects() throws -> [String] { ["acme", "docs"] }
    func add(_ command: WatsonAddCommand) throws {}
    func reportDay() throws -> WatsonReport { Self.emptyReport }
    func reportWeek(containing reference: Date) throws -> WatsonReport { Self.emptyReport }
    func recentLog() throws -> [WatsonLogFrame] {
        [WatsonLogFrame(project: "acme", tags: ["dev"], start: "2026-12-07T09:00:00+01:00"),
         WatsonLogFrame(project: "docs", tags: [], start: "2026-12-07T11:00:00+01:00")]
    }
    func runningFrame() throws -> WatsonRunningFrame? { nil }
    func setRunningFrame(_ frame: WatsonRunningFrame) throws {}
    func clearRunningFrame() throws {}
    func stopTime(project: String, startEpoch: Int) throws -> Date? { nil }
}
