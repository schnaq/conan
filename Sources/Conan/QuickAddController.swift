import AppKit
import Carbon.HIToolbox
import SwiftUI
import ConanCore

/// Owns the global quick-add shortcut (⌃⌥⌘T) and the floating bar it opens.
@MainActor
final class QuickAddController: ObservableObject {
    /// Shown in the settings menu so the shortcut is discoverable.
    static let shortcutLabel = "⌃⌥⌘T"
    private static let keyCode = kVK_ANSI_T
    private static let modifiers = controlKey | optionKey | cmdKey
    /// Where the bar's top edge sits, as a fraction of the screen height from the top.
    private static let topOffset: CGFloat = 0.22

    /// Set when the shortcut couldn't be registered; the popover shows it.
    @Published private(set) var hotKeyError: String?

    private let store: SessionStore
    private let ticker: Ticker
    private var hotKey: GlobalHotKey?
    private lazy var panel = makePanel()

    init(store: SessionStore, ticker: Ticker) {
        self.store = store
        self.ticker = ticker
        hotKey = GlobalHotKey(keyCode: Self.keyCode, modifiers: Self.modifiers) { [weak self] in
            Task { @MainActor in self?.toggle() }
        }
        if hotKey == nil {
            hotKeyError = "Quick add shortcut \(Self.shortcutLabel) is taken by another app."
        }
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
