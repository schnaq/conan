import SwiftUI
import AppKit
import ConanCore
import ConanMacropad

/// The gear in the popover header: rarely changed settings, updates and Quit.
struct SettingsMenu: View {
    @EnvironmentObject private var updater: UpdaterController
    @EnvironmentObject private var macropad: MacropadBridge
    @State private var launchAtLogin = false
    @AppStorage(SessionStore.remindWhenIdleDefaultsKey) private var remindWhenIdle = false
    @AppStorage(SessionStore.hideMenuBarClockDefaultsKey) private var hideClock = false
    @AppStorage(MacropadBridge.enabledDefaultsKey) private var macropadEnabled = false

    var body: some View {
        Menu {
            Toggle("Start at login", isOn: $launchAtLogin)
            Toggle("Remind me when I'm not tracking", isOn: $remindWhenIdle)
            Toggle("Hide timer in menu bar", isOn: $hideClock)
            Toggle("Automatically check for updates", isOn: updater.automaticChecksBinding)
            Toggle(macropadTitle, isOn: $macropadEnabled)
            Divider()
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
            Text("Conan \(AppInfo.version)")
            Divider()
            Button("Quit Conan") { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "gearshape")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Settings")
        .onChange(of: launchAtLogin) { newValue in
            _ = try? LoginItem.setEnabled(newValue)
            launchAtLogin = LoginItem.isEnabled
        }
        .onChange(of: remindWhenIdle) { enabled in
            if enabled { Notifier.requestAuthorization() }
        }
        .onChange(of: macropadEnabled) { macropad.setEnabled($0) }
        .onAppear {
            launchAtLogin = LoginItem.isEnabled
            if remindWhenIdle { Notifier.requestAuthorization() }
        }
    }

    private var macropadTitle: String {
        guard macropadEnabled else { return "Connect MacroPad" }
        return macropad.status == .connected ? "Connect MacroPad (connected)" : "Connect MacroPad (searching…)"
    }
}
