import AppKit
import SwiftUI
import ConanCore

/// Catches the quick-add panel's history keys before the text field does, so
/// rows can be picked while typing focus stays in the field: plain Up/Down
/// move the highlight, ⌘Return acts on the highlighted row. Keys that do
/// nothing here pass through to the field, and so do arrows while an input
/// method is composing (they pick its candidates).
@MainActor
final class HistoryKeyMonitor {
    private static let downKeyCode: UInt16 = 125     // kVK_DownArrow
    private static let upKeyCode: UInt16 = 126       // kVK_UpArrow
    private static let returnKeyCode: UInt16 = 36    // kVK_Return
    private static let enterKeyCode: UInt16 = 76     // kVK_ANSI_KeypadEnter
    /// The modifiers that tell a plain arrow from a shortcut.
    private static let relevantModifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    private var monitor: Any?
    private var selection: Binding<String?>?
    private var rowIDs: (() -> [String])?
    private var onCommandReturn: ((String) -> Void)?

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    /// `selection` is the highlighted row's id; `onCommandReturn` gets it.
    /// The closures must not hold the view, or the monitor would keep it alive.
    func install(selection: Binding<String?>, rowIDs: @escaping () -> [String],
                 onCommandReturn: @escaping (String) -> Void) {
        self.selection = selection
        self.rowIDs = rowIDs
        self.onCommandReturn = onCommandReturn
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = event.window as? QuickAddPanel else { return event }
            return self.handle(event, isComposing: Self.isComposing(in: panel)) ? nil : event
        }
    }

    func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// Whether the event was used. `isComposing`: an input method has marked text.
    func handle(_ event: NSEvent, isComposing: Bool) -> Bool {
        let held = event.modifierFlags.intersection(Self.relevantModifiers)
        switch (event.keyCode, held) {
        case (Self.downKeyCode, []): return !isComposing && move(by: 1)
        case (Self.upKeyCode, []): return !isComposing && move(by: -1)
        case (Self.returnKeyCode, .command), (Self.enterKeyCode, .command):
            // Without a highlighted row ⌘Return stays the field's plain Return.
            guard let selected = selection?.wrappedValue else { return false }
            onCommandReturn?(selected)
            return true
        default: return false
        }
    }

    /// Whether the highlighted row changed.
    private func move(by delta: Int) -> Bool {
        guard let selection, let rowIDs else { return false }
        let next = QuickAddHistory.step(selection.wrappedValue, by: delta, in: rowIDs())
        guard next != selection.wrappedValue else { return false }
        selection.wrappedValue = next
        return true
    }

    private static func isComposing(in window: NSWindow) -> Bool {
        (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }
}
