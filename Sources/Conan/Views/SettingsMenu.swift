import SwiftUI
import AppKit
import ConanCore
import ConanMacropad

/// The gear in the popover header: rarely changed settings, updates and Quit.
///
/// Menu content becomes `NSMenuItem`s, so side effects go through bindings and
/// modifiers on the menu rather than through modifiers on the individual items.
struct SettingsMenu: View {
    @EnvironmentObject private var updater: UpdaterController
    @EnvironmentObject private var macropad: MacropadBridge
    @EnvironmentObject private var shortcuts: ShortcutCenter
    /// A failed settings change, shown by the popover (the gear has no room).
    @Binding var error: String?
    @State private var launchAtLogin = false
    @AppStorage(SessionStore.remindWhenIdleDefaultsKey) private var remindWhenIdle = false
    @AppStorage(SessionStore.hideMenuBarClockDefaultsKey) private var hideClock = false
    @AppStorage(MacropadBridge.enabledDefaultsKey) private var macropadEnabled = false

    var body: some View {
        Menu {
            Toggle("Start at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
            Toggle("Remind me when I'm not tracking", isOn: $remindWhenIdle)
            Toggle("Hide timer in menu bar", isOn: $hideClock)
            Toggle(macropadTitle, isOn: $macropadEnabled)
            Divider()
            Toggle("Automatically check for updates", isOn: updater.automaticChecksBinding)
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
            Divider()
            Text("Quick add: \(shortcuts.label(for: .quickAdd) ?? "off")")
            Text("Stop all: \(shortcuts.label(for: .stopAll) ?? "off")")
            Text("Resume: \(shortcuts.label(for: .resumeAll) ?? "off")")
            Button("Keyboard Shortcuts…") { shortcuts.showSettings() }
            Divider()
            Text("Conan \(AppInfo.version)")
            Button("Quit Conan") { NSApplication.shared.terminate(nil) }
        } label: {
            Label("Settings", systemImage: "gearshape")
                .labelStyle(.iconOnly)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Settings")
        .onChange(of: macropadEnabled) { macropad.setEnabled($0) }
        .onAppear { launchAtLogin = LoginItem.isEnabled }
        // Runs on appear and whenever the setting changes: ask for permission while enabled.
        .task(id: remindWhenIdle) {
            if remindWhenIdle { Notifier.requestAuthorization() }
        }
    }

    private var macropadTitle: String {
        guard macropadEnabled else { return "Connect MacroPad" }
        return macropad.status == .connected ? "Connect MacroPad (connected)" : "Connect MacroPad (searching…)"
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            launchAtLogin = try LoginItem.setEnabled(enabled)
            error = nil
        } catch let failure {
            launchAtLogin = LoginItem.isEnabled
            error = "Couldn't change start at login: \(failure.localizedDescription)"
        }
    }
}
