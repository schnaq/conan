import AppKit
import Carbon.HIToolbox
import ConanCore

/// Records a new shortcut the way System Settings does: click a field, press
/// the keys. Esc cancels, Delete turns the shortcut off, clicking elsewhere
/// cancels. The global shortcuts are paused meanwhile so pressing one records
/// it instead of running it.
@MainActor
final class ShortcutRecording: ObservableObject {
    /// The action whose field is recording, if any.
    @Published private(set) var active: ShortcutAction?
    /// Modifiers held down right now, shown while recording.
    @Published private(set) var held: ShortcutModifiers = []
    /// Why the last attempt for an action didn't take.
    @Published private(set) var problems: [ShortcutAction: String] = [:]

    private let center: ShortcutCenter
    private var monitor: Any?

    init(center: ShortcutCenter) {
        self.center = center
    }

    func start(_ action: ShortcutAction) {
        center.pause()
        active = action
        held = []
        problems = problems.filter { $0.key != action }
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .leftMouseDown]) { [weak self] event in
            self?.handle(event) ?? event   // local monitors run on the main thread
        }
    }

    /// Ends recording without changes. Safe to call when not recording.
    func cancel() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        active = nil
        held = []
        center.resume()
    }

    /// Cancels and forgets the problems shown, for when the window closes.
    func reset() {
        cancel()
        problems = [:]
    }

    /// Turns `action`'s shortcut off.
    func clear(_ action: ShortcutAction) {
        cancel()
        apply(nil, to: action)
    }

    func restoreDefaults() {
        reset()
        center.restoreDefaults()
    }

    /// Returns nil to swallow the event while it's used for recording.
    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let action = active else { return event }
        switch event.type {
        case .flagsChanged:
            held = ShortcutSystem.modifiers(event.modifierFlags)
            return nil
        case .leftMouseDown:
            cancel()   // a click on a field starts it again right after
            return event
        case .keyDown:
            record(event, for: action)
            return nil
        default:
            return event
        }
    }

    private func record(_ event: NSEvent, for action: ShortcutAction) {
        guard !event.isARepeat else { return }
        let modifiers = ShortcutSystem.modifiers(event.modifierFlags)
        let keyCode = UInt32(event.keyCode)
        if modifiers.isEmpty && keyCode == KeyCode.escape { return cancel() }
        if modifiers.isEmpty && (keyCode == KeyCode.delete || keyCode == KeyCode.forwardDelete) {
            return clear(action)
        }
        let shortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
        if let problem = center.problem(with: shortcut, for: action) {
            // Like System Settings: refuse and keep listening for another try.
            problems = problems.merging([action: problem.message]) { $1 }
            NSSound.beep()
            return
        }
        cancel()
        apply(shortcut, to: action)
    }

    private func apply(_ shortcut: Shortcut?, to action: ShortcutAction) {
        let message = center.assign(shortcut, to: action)?.message
        problems = problems.filter { $0.key != action }.merging(message.map { [action: $0] } ?? [:]) { $1 }
    }
}
