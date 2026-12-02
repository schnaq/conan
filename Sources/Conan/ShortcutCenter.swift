import AppKit
import ConanCore

/// Owns the global shortcuts: which combo runs which action, registering
/// them with the system, and saving changes.
@MainActor
final class ShortcutCenter: ObservableObject {
    /// Enabled shortcuts; a missing action is turned off.
    @Published private(set) var shortcuts: [ShortcutAction: Shortcut]
    /// Set when a saved shortcut couldn't be registered; the popover shows it.
    @Published private(set) var registrationError: String?

    private let settings: ShortcutSettings
    private let actions: [ShortcutAction: () -> Void]
    private var hotKeys: [ShortcutAction: GlobalHotKey] = [:]
    private lazy var window = ShortcutsWindow(center: self)
    private(set) var isPaused = false

    init(settings: ShortcutSettings = ShortcutSettings(), actions: [ShortcutAction: () -> Void]) {
        self.settings = settings
        self.actions = actions
        shortcuts = settings.all()
        registerAll()
    }

    /// Opens the "Keyboard Shortcuts" window.
    func showSettings() {
        window.show()
    }

    /// "⌃⌥⌘T", or nil when the shortcut is off.
    func label(for action: ShortcutAction) -> String? {
        shortcuts[action].map(ShortcutSystem.label)
    }

    /// Why `shortcut` can't go to `action`, before trying to register it.
    func problem(with shortcut: Shortcut, for action: ShortcutAction) -> ShortcutProblem? {
        Shortcuts.problem(with: shortcut, for: action, assigned: shortcuts, reserved: ShortcutSystem.reserved())
    }

    /// Stops all shortcuts from firing, so they can be recorded.
    func pause() {
        guard !isPaused else { return }
        isPaused = true
        hotKeys = [:]
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        registerAll()
    }

    /// Assigns `shortcut` (nil turns it off) and saves it. On a problem the
    /// previous shortcut stays.
    @discardableResult
    func assign(_ shortcut: Shortcut?, to action: ShortcutAction) -> ShortcutProblem? {
        resume()
        if let shortcut, let problem = problem(with: shortcut, for: action) { return problem }
        hotKeys[action] = nil   // unregisters the old combo, in case it's registered again
        if let shortcut {
            guard let hotKey = makeHotKey(shortcut, for: action) else {
                hotKeys[action] = shortcuts[action].flatMap { makeHotKey($0, for: action) }
                return .takenByOtherApp
            }
            hotKeys[action] = hotKey
        }
        settings.set(shortcut, for: action)
        shortcuts = settings.all()
        updateRegistrationError()   // another shortcut may still be unregistered
        return nil
    }

    func restoreDefaults() {
        settings.restoreDefaults()
        shortcuts = settings.all()
        isPaused = false
        registerAll()
    }

    private func registerAll() {
        hotKeys = [:]   // unregister first, or the same combos can't be registered again
        hotKeys = shortcuts.reduce(into: [:]) { result, entry in
            result[entry.key] = makeHotKey(entry.value, for: entry.key)
        }
        updateRegistrationError()
    }

    /// Names every enabled shortcut that isn't registered, or clears the error.
    private func updateRegistrationError() {
        let failed = ShortcutAction.allCases.filter { shortcuts[$0] != nil && hotKeys[$0] == nil }
        let taken = failed.compactMap { label(for: $0) }.joined(separator: " and ")
        let isOne = failed.count == 1
        let subject = isOne ? "Shortcut \(taken) is" : "Shortcuts \(taken) are"
        registrationError = failed.isEmpty ? nil
            : "\(subject) taken by another app. Change \(isOne ? "it" : "them") under the gear → Keyboard Shortcuts…"
    }

    private func makeHotKey(_ shortcut: Shortcut, for action: ShortcutAction) -> GlobalHotKey? {
        guard let run = actions[action] else { return nil }
        return GlobalHotKey(keyCode: Int(shortcut.keyCode), modifiers: Int(shortcut.modifiers.rawValue)) {
            Task { @MainActor in run() }
        }
    }
}
