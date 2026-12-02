import Carbon.HIToolbox

/// A system-wide keyboard shortcut via Carbon's `RegisterEventHotKey`, which
/// needs no Accessibility permission. Calls `action` on the main thread.
final class GlobalHotKey {
    private static let signature: OSType = 0x434E_414E // "CNAN"
    private static var nextID: UInt32 = 1

    private let id: UInt32
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    /// Fails (returns nil) when the shortcut can't be registered, e.g. because
    /// another app already holds it.
    init?(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // Every registered hotkey's handler sees every hotkey press, so each
        // one handles only its own id and passes the rest on.
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
                guard hotKey.isOwn(event) else { return OSStatus(eventNotHandledErr) }
                hotKey.action()
                return noErr
            },
            1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handlerRef
        )
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        // Exclusive: fails when another app already registered the combo,
        // instead of silently sharing it.
        let keyStatus = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID,
                                            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &hotKeyRef)
        guard handlerStatus == noErr, keyStatus == noErr else {
            unregister()
            return nil
        }
    }

    deinit { unregister() }

    private func isOwn(_ event: EventRef) -> Bool {
        var pressed = EventHotKeyID()
        let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                       nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
        return status == noErr && pressed.signature == Self.signature && pressed.id == id
    }

    private func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }
}
