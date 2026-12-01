import SwiftUI
import AppKit
import ConanCore
import ConanMacropad

/// Gear button in the popover footer that opens a native menu with all app settings.
///
/// Menu content becomes `NSMenuItem`s, so `onChange` handlers live on the `Menu` itself
/// rather than on the individual toggles.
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
            Toggle(macropadTitle, isOn: $macropadEnabled)
            Divider()
            Toggle("Automatically check for updates", isOn: updater.automaticChecksBinding)
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
            Divider()
            Text("Conan \(AppInfo.version)")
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
        guard macropadEnabled else { return "MacroPad" }
        return macropad.status == .connected ? "MacroPad (connected)" : "MacroPad (searching…)"
    }
}
