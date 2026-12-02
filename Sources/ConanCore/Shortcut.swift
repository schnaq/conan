import Foundation

/// Modifier keys of a global shortcut. The raw values are Carbon's modifier
/// flags (`cmdKey`, `shiftKey`, `optionKey`, `controlKey`), so they go straight
/// to `RegisterEventHotKey`.
public struct ShortcutModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let command = ShortcutModifiers(rawValue: 0x0100)
    public static let shift = ShortcutModifiers(rawValue: 0x0200)
    public static let option = ShortcutModifiers(rawValue: 0x0800)
    public static let control = ShortcutModifiers(rawValue: 0x1000)
    public static let all: ShortcutModifiers = [.control, .option, .shift, .command]

    /// "⌃⌥⇧⌘", in the order macOS menus show them.
    public var symbols: String {
        [(Self.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            .filter { contains($0.0) }
            .map(\.1)
            .joined()
    }
}

/// A global keyboard shortcut: a virtual key code (`kVK_*`) plus modifiers.
public struct Shortcut: Codable, Hashable, Sendable {
    public let keyCode: UInt32
    public let modifiers: ShortcutModifiers

    /// Keeps only ⌃⌥⇧⌘ (drops Caps Lock, Fn and the like).
    public init(keyCode: UInt32, modifiers: ShortcutModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(.all)
    }
}

/// What a global shortcut does.
public enum ShortcutAction: String, CaseIterable, Sendable {
    case quickAdd
    case stopAll
    case resumeAll

    public var title: String {
        switch self {
        case .quickAdd: return "Open quick-add bar"
        case .stopAll: return "Stop all projects"
        case .resumeAll: return "Resume stopped projects"
        }
    }

    /// ⌃⌥⌘T, ⌃⌥⌘. and ⌃⌥⌘R: macOS assigns nothing to ⌃⌥⌘ by default.
    public var defaultShortcut: Shortcut {
        let modifiers: ShortcutModifiers = [.control, .option, .command]
        switch self {
        case .quickAdd: return Shortcut(keyCode: KeyCode.t, modifiers: modifiers)
        case .stopAll: return Shortcut(keyCode: KeyCode.period, modifiers: modifiers)
        case .resumeAll: return Shortcut(keyCode: KeyCode.r, modifiers: modifiers)
        }
    }
}

/// Why a shortcut can't be used.
public enum ShortcutProblem: Error, Equatable, Sendable {
    /// No ⌃, ⌥ or ⌘ (and not a function key).
    case needsModifier
    /// Only ⌘ or ⇧⌘: apps use those for their menu commands.
    case appMenuShortcut
    /// An enabled shortcut in System Settings → Keyboard → Keyboard Shortcuts.
    case usedByMacOS
    /// Another Conan shortcut has it.
    case usedBy(ShortcutAction)
    /// Registering it failed, usually because another app holds it.
    case takenByOtherApp

    public var message: String {
        switch self {
        case .needsModifier: return "Add ⌃, ⌥ or ⌘ to the shortcut."
        case .appMenuShortcut: return "Apps use ⌘ and ⇧⌘ shortcuts for menu commands. Add ⌃ or ⌥."
        case .usedByMacOS: return "macOS already uses this shortcut."
        case .usedBy(let action): return "Already used for “\(action.title)”."
        case .takenByOtherApp: return "Another app already uses this shortcut."
        }
    }
}

public enum Shortcuts {
    /// Whether `shortcut` may be assigned to `action`. `assigned` holds the
    /// current shortcuts, `reserved` the ones macOS uses.
    public static func problem(with shortcut: Shortcut, for action: ShortcutAction,
                               assigned: [ShortcutAction: Shortcut],
                               reserved: Set<Shortcut>) -> ShortcutProblem? {
        let standalone = shortcut.modifiers.intersection([.control, .option, .command]).isEmpty
        if standalone && !KeyCode.function.contains(shortcut.keyCode) { return .needsModifier }
        if shortcut.modifiers == .command || shortcut.modifiers == [.shift, .command] { return .appMenuShortcut }
        if reserved.contains(shortcut) { return .usedByMacOS }
        if let other = assigned.first(where: { $0.key != action && $0.value == shortcut })?.key {
            return .usedBy(other)
        }
        return nil
    }

    /// The label of a key whose meaning doesn't depend on the keyboard layout
    /// (Return, arrows, F-keys, …); nil for character keys.
    public static func fixedKeyName(_ keyCode: UInt32) -> String? {
        if let index = KeyCode.function.firstIndex(of: keyCode) { return "F\(index + 1)" }
        return KeyCode.names[keyCode]
    }
}

/// Virtual key codes (Carbon's `kVK_*`) the core needs. They name physical
/// key positions, so only the layout-independent keys get fixed labels.
public enum KeyCode {
    public static let r: UInt32 = 0x0F
    public static let t: UInt32 = 0x11
    public static let period: UInt32 = 0x2F
    public static let `return`: UInt32 = 0x24
    public static let tab: UInt32 = 0x30
    public static let space: UInt32 = 0x31
    public static let delete: UInt32 = 0x33
    public static let escape: UInt32 = 0x35
    public static let forwardDelete: UInt32 = 0x75

    /// F1…F20, in order.
    static let function: [UInt32] = [
        0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65, 0x6D,
        0x67, 0x6F, 0x69, 0x6B, 0x71, 0x6A, 0x40, 0x4F, 0x50, 0x5A,
    ]

    static let names: [UInt32: String] = [
        `return`: "↩", tab: "⇥", space: "Space", delete: "⌫", escape: "⎋", forwardDelete: "⌦",
        0x4C: "⌤",   // keypad Enter
        0x73: "↖", 0x77: "↘", 0x74: "⇞", 0x79: "⇟",   // Home, End, Page Up, Page Down
        0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑",
    ]
}

/// Stores the shortcuts in `UserDefaults`. A missing or unreadable value
/// means the default; a stored nil means the user turned the shortcut off.
public struct ShortcutSettings {
    private struct Stored: Codable {
        let shortcut: Shortcut?
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public static func defaultsKey(_ action: ShortcutAction) -> String {
        "shortcut.\(action.rawValue)"
    }

    public func shortcut(for action: ShortcutAction) -> Shortcut? {
        guard let data = defaults.data(forKey: Self.defaultsKey(action)),
              let stored = try? JSONDecoder().decode(Stored.self, from: data)
        else { return action.defaultShortcut }
        return stored.shortcut
    }

    /// All enabled shortcuts.
    public func all() -> [ShortcutAction: Shortcut] {
        ShortcutAction.allCases.reduce(into: [:]) { result, action in
            result[action] = shortcut(for: action)
        }
    }

    /// `nil` turns the shortcut off.
    public func set(_ shortcut: Shortcut?, for action: ShortcutAction) {
        guard let data = try? JSONEncoder().encode(Stored(shortcut: shortcut)) else { return }
        defaults.set(data, forKey: Self.defaultsKey(action))
    }

    public func restoreDefaults() {
        ShortcutAction.allCases.forEach { defaults.removeObject(forKey: Self.defaultsKey($0)) }
    }
}
