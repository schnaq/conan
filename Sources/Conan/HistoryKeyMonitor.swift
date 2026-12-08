import AppKit
import SwiftUI
import ConanCore

/// Catches the quick-add panel's history keys before the text field does, so
/// rows can be picked while typing focus stays in the field: plain Up/Down
/// move the highlight, ⌘Return acts on the highlighted row. Keys that do
/// nothing here pass through to the field.
@MainActor
final class HistoryKeyMonitor {
    private static let downKeyCode: UInt16 = 125     // kVK_DownArrow
    private static let upKeyCode: UInt16 = 126       // kVK_UpArrow
    private static let returnKeyCode: UInt16 = 36    // kVK_Return
    private static let enterKeyCode: UInt16 = 76     // kVK_ANSI_KeypadEnter
    private static let modifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    private var monitor: Any?
    private var selection: Binding<Int?>?
    private var rowCount: (() -> Int)?
    private var onCommandReturn: ((Int) -> Void)?

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    /// `onCommandReturn` gets the highlighted row. The closures must not hold
    /// the view, or the monitor would keep it alive.
    func install(selection: Binding<Int?>, rowCount: @escaping () -> Int,
                 onCommandReturn: @escaping (Int) -> Void) {
        self.selection = selection
        self.rowCount = rowCount
        self.onCommandReturn = onCommandReturn
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window is QuickAddPanel else { return event }
            return self.handle(event) ? nil : event
        }
    }

    func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// Whether the event was used.
    private func handle(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection(Self.modifiers)
        switch (event.keyCode, held) {
        case (Self.downKeyCode, []): return move(by: 1)
        case (Self.upKeyCode, []): return move(by: -1)
        case (Self.returnKeyCode, .command), (Self.enterKeyCode, .command):
            // Without a highlighted row ⌘Return stays the field's plain Return.
            guard let row = selection?.wrappedValue else { return false }
            onCommandReturn?(row)
            return true
        default: return false
        }
    }

    /// Whether the highlighted row changed.
    private func move(by delta: Int) -> Bool {
        guard let selection, let rowCount else { return false }
        let next = QuickAddHistory.step(selection.wrappedValue, by: delta, count: rowCount())
        guard next != selection.wrappedValue else { return false }
        selection.wrappedValue = next
        return true
    }
}
