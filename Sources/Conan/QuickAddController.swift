import AppKit
import Combine
import SwiftUI
import ConanCore

/// What the global shortcuts do: open the quick-add bar, stop everything at
/// once, or resume what was stopped. `ShortcutCenter` decides which keys trigger them.
@MainActor
final class QuickAddController: ObservableObject {
    /// Where the bar's top edge sits, as a fraction of the screen height from the top.
    private static let topOffset: CGFloat = 0.22

    private let store: SessionStore
    private let ticker: Ticker
    private lazy var panel = makePanel()
    /// Refits the open panel when recent projects arrive after it was sized.
    private var historyUpdates: AnyCancellable?

    init(store: SessionStore, ticker: Ticker) {
        self.store = store
        self.ticker = ticker
    }

    /// Stops everything right away and says what stopped, since there is no
    /// preview. "Resume all" in the popover brings it back.
    func stopAll() {
        store.reconcile()   // don't act on a session the terminal already stopped
        guard let main = store.main else {
            NSSound.beep()
            return
        }
        let summary = QuickAdd.stopAllSummary(main: main.project, sideCount: store.sideProjects.count)
        store.stopAll()
        Notifier.requestAuthorization {
            Task { @MainActor in Notifier.notifyStopped(summary) }
        }
    }

    /// Restarts the setup of the last stop-all ("Resume all" in the popover)
    /// and says what resumed. Beeps when something runs or nothing was stopped.
    func resumeAll() {
        store.reconcile()
        guard store.main == nil, let setup = store.lastSetup else {
            NSSound.beep()
            return
        }
        let summary = QuickAdd.stopAllSummary(main: setup.mainProject, sideCount: setup.sides.count)
        store.resumeAll()
        Notifier.requestAuthorization {
            Task { @MainActor in Notifier.notifyResumed(summary) }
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
        historyUpdates = store.$recentCombos.dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refitKeepingTop() }
    }

    private func close() {
        historyUpdates = nil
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

    private func refitKeepingTop() {
        guard let content = panel.contentView else { return }
        let height = content.fittingSize.height
        let frame = panel.frame
        panel.setFrame(CGRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height),
                       display: true)
    }

    private func makePanel() -> QuickAddPanel {
        let panel = QuickAddPanel()
        panel.onDismiss = { [weak self] in self?.close() }
        return panel
    }
}

/// A borderless floating panel that takes keyboard input without activating
/// the app (like Spotlight), and goes away when it loses focus or on Esc.
/// Whenever it becomes key, its first text field gets the caret, so typing
/// works right away. SwiftUI's own focus requests run before the panel is
/// key and are dropped, so this is done in AppKit.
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

    override func becomeKey() {
        super.becomeKey()
        focusFirstTextField()
    }

    private func focusFirstTextField() {
        guard let field = contentView.flatMap(Self.firstTextField) else {
            assertionFailure("Quick-add panel has no text field to focus")
            return
        }
        guard field.currentEditor() == nil else { return }  // already editing
        if !makeFirstResponder(field) {
            assertionFailure("Quick-add input refused to become first responder")
        }
    }

    /// The topmost editable field, depth-first in view order.
    private static func firstTextField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap(firstTextField).first
    }

    override func cancelOperation(_ sender: Any?) { onDismiss?() }

    override func resignKey() {
        super.resignKey()
        onDismiss?()
    }
}
