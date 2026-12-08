import AppKit
import SwiftUI
import XCTest
@testable import Conan
import ConanCore

/// The quick-add bar must accept typing the moment the shortcut opens it (#28).
@MainActor
final class QuickAddPanelFocusTests: XCTestCase {
    private static let panelSize = CGRect(x: 0, y: 0, width: 300, height: 80)
    private static let settleTime: TimeInterval = 0.2

    private var panel: QuickAddPanel!

    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
        panel = QuickAddPanel()
    }

    override func tearDown() {
        panel.orderOut(nil)
        panel = nil
        super.tearDown()
    }

    func testQuickAddInputIsFocusedAsSoonAsThePanelIsKey() {
        let stateURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("conan-focus-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: stateURL) }
        let store = SessionStore(watson: nil, stateURL: stateURL)
        show(QuickAddView(onDone: {}).environmentObject(store).environmentObject(Ticker()))

        XCTAssertTrue(panel.isKeyWindow)
        XCTAssertTrue(isEditingTextField(in: panel), "typing would go nowhere")
    }

    func testSwiftUIFocusStateFollowsTheAppKitFocus() {
        let focus = FocusProbe()
        show(FocusProbeView(probe: focus))

        RunLoop.main.run(until: Date().addingTimeInterval(Self.settleTime))

        XCTAssertTrue(focus.isFocused, "ghost completion and Tab-accept read @FocusState")
    }

    // MARK: - Helpers

    private func show(_ view: some View) {
        panel.contentView = NSHostingView(rootView: view)
        panel.setFrame(Self.panelSize, display: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func isEditingTextField(in window: NSWindow) -> Bool {
        guard let editor = window.firstResponder as? NSTextView else { return false }
        return editor.delegate is NSTextField
    }
}

/// Records what SwiftUI thinks about the field's focus, like `CompletingTextField` does.
private final class FocusProbe {
    var isFocused = false
}

private struct FocusProbeView: View {
    let probe: FocusProbe
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack {
            Text("Not tracking")
            TextField("project", text: $text)
                .focused($isFocused)
                .onChange(of: isFocused) { probe.isFocused = $0 }
        }
    }
}
