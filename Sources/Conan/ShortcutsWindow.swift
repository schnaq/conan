import AppKit
import SwiftUI

/// The small "Keyboard Shortcuts" window opened from the gear menu. A plain
/// `NSWindow`, since SwiftUI's `Settings` scene is hard to open from a
/// menu-bar-only app on macOS 13.
@MainActor
final class ShortcutsWindow: NSObject, NSWindowDelegate {
    /// The center owns this window and outlives it.
    private unowned let center: ShortcutCenter
    private lazy var recording = ShortcutRecording(center: center)
    private var window: NSWindow?

    init(center: ShortcutCenter) {
        self.center = center
    }

    func show() {
        let window = self.window ?? makeWindow()
        if self.window == nil { window.center() }
        self.window = window
        // A menu-bar app isn't active by default; without this the window
        // shows behind other apps and gets no key presses.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        recording.cancel()
    }

    func windowWillClose(_ notification: Notification) {
        recording.reset()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                              backing: .buffered, defer: true)
        window.title = "Keyboard Shortcuts"
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The hosting controller sizes the window to the view.
        window.contentViewController = NSHostingController(
            rootView: ShortcutsSettingsView()
                .environmentObject(center)
                .environmentObject(recording)
        )
        return window
    }
}
