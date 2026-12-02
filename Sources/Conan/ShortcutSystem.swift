import AppKit
import Carbon.HIToolbox
import ConanCore

/// macOS glue for shortcuts: labels in the current keyboard layout, the
/// shortcuts macOS itself uses, and modifiers from key events.
enum ShortcutSystem {
    /// "⌃⌥⌘T" — with the key as printed on the user's keyboard (Z and Y swap
    /// on a German layout, for example).
    static func label(_ shortcut: Shortcut) -> String {
        shortcut.modifiers.symbols + keyName(shortcut.keyCode)
    }

    /// Shortcuts that are switched on in System Settings → Keyboard → Keyboard Shortcuts.
    static func reserved() -> Set<Shortcut> {
        var unmanaged: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanaged) == noErr,
              let entries = unmanaged?.takeRetainedValue() as? [[String: Any]]
        else { return [] }
        return Set(entries.compactMap { entry -> Shortcut? in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true,
                  let code = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let flags = entry[kHISymbolicHotKeyModifiers as String] as? Int
            else { return nil }
            return Shortcut(keyCode: UInt32(code), modifiers: ShortcutModifiers(rawValue: UInt32(flags)))
        })
    }

    static func modifiers(_ flags: NSEvent.ModifierFlags) -> ShortcutModifiers {
        let pairs: [(NSEvent.ModifierFlags, ShortcutModifiers)] = [
            (.control, .control), (.option, .option), (.shift, .shift), (.command, .command),
        ]
        return pairs.reduce(into: []) { result, pair in
            if flags.contains(pair.0) { result.insert(pair.1) }
        }
    }

    private static func keyName(_ keyCode: UInt32) -> String {
        Shortcuts.fixedKeyName(keyCode) ?? character(for: keyCode)?.uppercased() ?? "#\(keyCode)"
    }

    /// The character the key types without modifiers, in the current layout.
    private static func character(for keyCode: UInt32) -> String? {
        let source = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
        let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
            // Input methods (e.g. Japanese) have no layout data; use the ASCII-capable one.
            ?? TISGetInputSourceProperty(TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue(),
                                         kTISPropertyUnicodeKeyLayoutData)
        guard let layoutData else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(layoutData).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes -> String? in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var deadKeys: UInt32 = 0
            var length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                                        UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit),
                                        &deadKeys, chars.count, &length, &chars)
            guard status == noErr, length > 0 else { return nil }
            let text = String(utf16CodeUnits: chars, count: length)
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
        }
    }
}
