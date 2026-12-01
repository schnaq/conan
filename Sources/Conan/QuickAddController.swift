import AppKit
import Carbon.HIToolbox
import SwiftUI
import ConanCore

/// Owns the global shortcuts: ⌃⌥⌘T opens the quick-add bar, ⌃⌥⌘. stops
/// everything at once.
@MainActor
final class QuickAddController: ObservableObject {
    /// Shown in the settings menu so the shortcuts are discoverable.
    static let shortcutLabel = "⌃⌥⌘T"
    static let stopAllShortcutLabel = "⌃⌥⌘."
    private static let modifiers = controlKey | optionKey | cmdKey
    /// Where the bar's top edge sits, as a fraction of the screen height from the top.
    private static let topOffset: CGFloat = 0.22

    /// Set when a shortcut couldn't be registered; the popover shows it.
    @Published private(set) var hotKeyError: String?

    private let store: SessionStore
    private let ticker: Ticker
    private var hotKeys: [GlobalHotKey] = []
    private lazy var panel = makePanel()

    init(store: SessionStore, ticker: Ticker) {
        self.store = store
        self.ticker = ticker
        register(kVK_ANSI_T, label: Self.shortcutLabel) { $0.toggle() }
        register(kVK_ANSI_Period, label: Self.stopAllShortcutLabel) { $0.stopAll() }
    }

    private func register(_ keyCode: Int, label: String, action: @escaping (QuickAddController) -> Void) {
        let hotKey = GlobalHotKey(keyCode: keyCode, modifiers: Self.modifiers) { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                action(self)
            }
        }
        guard let hotKey else {
            let taken = "Shortcut \(label) is taken by another app."
            hotKeyError = [hotKeyError, taken].compactMap { $0 }.joined(separator: " ")
            return
        }
        hotKeys.append(hotKey)
    }

    /// Stops everything right away and says what stopped, since there is no
    /// preview. "Resume all" in the popover brings it back.
    private func stopAll() {
        store.reconcile()   // don't act on a session the terminal already stopped
        guard let main = store.main else {
            NSSound.beep()
            return
        }
        let summary = QuickAdd.stopAllSummary(main: main.project, sideCount: store.sideProjects.count)
        store.stopAll()
        Notifier.requestAuthorization()
        Notifier.notifyStopped(summary)
    }

    func toggle() {
        panel.isVisible ? close() : show()
    }

    private func show() {
        store.reconcile()        // reflect a terminal `watson start`/`stop`
        store.refreshProjects()  // fresh completions
        let root = QuickAddView(onDone: { [weak self] in self?.close() })
            .environmentObject(store)
            .environmentObject(ticker)
        panel.contentView = NSHostingView(rootView: root)
        position(panel)
        panel.makeKeyAndOrderFront(nil)
    }

    private func close() {
        panel.orderOut(nil)
        panel.contentView = nil  // the next open starts with an empty line
    }

    private func position(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main,
              let content = panel.contentView
        else { return }
        let size = content.fittingSize
        let visible = screen.visibleFrame
        let top = visible.maxY - visible.height * Self.topOffset
        panel.setFrame(CGRect(x: visible.midX - size.width / 2, y: top - size.height,
                              width: size.width, height: size.height), display: true)
    }

    private func makePanel() -> QuickAddPanel {
        let panel = QuickAddPanel()
        panel.onDismiss = { [weak self] in self?.close() }
        return panel
    }
}

/// A borderless floating panel that takes keyboard input without activating
/// the app (like Spotlight), and goes away when it loses focus or on Esc.
final class QuickAddPanel: NSPanel {
    var onDismiss: (() -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { onDismiss?() }

    override func resignKey() {
        super.resignKey()
        onDismiss?()
    }
}
