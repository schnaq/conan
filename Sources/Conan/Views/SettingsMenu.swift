import SwiftUI
import AppKit
import ConanCore
import ConanMacropad

/// Popover footer: live MacroPad status on the left, a gear button on the right that
/// opens a native menu with all app settings.
///
/// Menu content becomes `NSMenuItem`s, so side effects go through bindings and
/// modifiers on the footer rather than through modifiers on the individual items.
struct SettingsMenu: View {
    @EnvironmentObject private var updater: UpdaterController
    @EnvironmentObject private var macropad: MacropadBridge
    @State private var launchAtLogin = false
    @State private var loginItemError: String?
    @AppStorage(SessionStore.remindWhenIdleDefaultsKey) private var remindWhenIdle = false
    @AppStorage(SessionStore.hideMenuBarClockDefaultsKey) private var hideClock = false
    @AppStorage(MacropadBridge.enabledDefaultsKey) private var macropadEnabled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let loginItemError {
                Text(loginItemError)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
            HStack {
                if macropadEnabled {
                    Text(macropadStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                menu
            }
        }
        .onChange(of: macropadEnabled) { macropad.setEnabled($0) }
        .onAppear { launchAtLogin = LoginItem.isEnabled }
        // Runs on appear and whenever the setting changes: ask for permission while enabled.
        .task(id: remindWhenIdle) {
            if remindWhenIdle { Notifier.requestAuthorization() }
        }
    }

    private var menu: some View {
        Menu {
            Toggle("Start at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
            Toggle("Remind me when I'm not tracking", isOn: $remindWhenIdle)
            Toggle("Hide timer in menu bar", isOn: $hideClock)
            Toggle("MacroPad", isOn: $macropadEnabled)
            Divider()
            Toggle("Automatically check for updates", isOn: updater.automaticChecksBinding)
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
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
    }

    private var macropadStatusText: String {
        macropad.status == .connected ? "MacroPad connected" : "MacroPad searching…"
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            launchAtLogin = try LoginItem.setEnabled(enabled)
            loginItemError = nil
        } catch {
            launchAtLogin = LoginItem.isEnabled
            loginItemError = "Couldn't change start at login: \(error.localizedDescription)"
        }
    }
}
