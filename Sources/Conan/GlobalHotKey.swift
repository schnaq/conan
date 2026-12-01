import Carbon.HIToolbox

/// A system-wide keyboard shortcut via Carbon's `RegisterEventHotKey`, which
/// needs no Accessibility permission. Calls `action` on the main thread.
final class GlobalHotKey {
    private static let signature: OSType = 0x434E_414E // "CNAN"

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    /// Fails (returns nil) when the shortcut can't be registered, e.g. because
    /// another app already holds it.
    init?(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue().action()
                return noErr
            },
            1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handlerRef
        )
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        let keyStatus = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), id,
                                            GetApplicationEventTarget(), 0, &hotKeyRef)
        guard handlerStatus == noErr, keyStatus == noErr else {
            unregister()
            return nil
        }
    }

    deinit { unregister() }

    private func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }
}
