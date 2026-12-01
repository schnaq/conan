import SwiftUI
import ConanCore

/// Root of the menu-bar popover: a Track tab (timer first) and a Report tab,
/// with the settings tucked behind the gear.
struct MenuBarContentView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var tab: PopoverTab = .track
    @State private var draft = TrackDraft()
    @State private var reportRange: ReportRange = .today

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if !store.watsonAvailable {
                watsonMissing
            } else if tab == .track {
                TrackView(tab: $tab, draft: $draft)
            } else {
                ReportTabView(range: $reportRange)
            }

            if let error = store.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .padding(14)
        .frame(width: 320)
        // Stopping commits frames, so the recent sessions change.
        .onChange(of: store.isRunning) { isRunning in
            if !isRunning { store.refreshProjects() }
        }
        .onAppear {
            tab = .track        // the popover always opens on the timer
            store.reconcile()   // reflect a terminal `watson start`/`stop` right away
            store.refreshProjects()
            store.refreshReport()
        }
    }

    private var header: some View {
        Picker("", selection: $tab) {
            Text("Track").tag(PopoverTab.track)
            Text("Report").tag(PopoverTab.report)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .disabled(!store.watsonAvailable)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .trailing) { SettingsMenu() }
    }

    private var watsonMissing: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("watson not found", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
            Text("Install watson (e.g. `brew install watson`) and reopen Conan.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

enum PopoverTab {
    case track, report
}
