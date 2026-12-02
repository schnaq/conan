import SwiftUI
import ConanCore

/// Root of the menu-bar popover: a Track tab (timer first) and a Report tab,
/// with the settings tucked behind the gear.
struct MenuBarContentView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var shortcuts: ShortcutCenter
    @State private var tab: PopoverTab = .track
    @State private var draft = TrackDraft()
    @State private var reportRange: ReportRange = .today
    @State private var settingsError: String?

    /// The popover keeps one size. `MenuBarExtra` re-centres a window whose
    /// content changes height instead of keeping it under the menu bar, so
    /// taller content scrolls instead of resizing the window.
    private static let popoverSize = CGSize(width: 320, height: 480)
    private static let padding: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
                .padding(.horizontal, Self.padding)

            content
                .frame(maxHeight: .infinity, alignment: .top)

            ForEach([store.lastError, settingsError, shortcuts.registrationError].compactMap { $0 }, id: \.self) { error in
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .padding(.horizontal, Self.padding)
            }
        }
        .padding(.vertical, Self.padding)
        .frame(width: Self.popoverSize.width, height: Self.popoverSize.height, alignment: .top)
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

    @ViewBuilder
    private var content: some View {
        if !store.watsonAvailable {
            watsonMissing
                .padding(.horizontal, Self.padding)
        } else {
            // The horizontal padding sits inside the scroll view so focus
            // rings and hover backgrounds aren't clipped at its edge.
            ScrollView {
                Group {
                    if tab == .track {
                        TrackView(tab: $tab, draft: $draft)
                    } else {
                        ReportTabView(range: $reportRange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Self.padding)
            }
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
        .overlay(alignment: .trailing) { SettingsMenu(error: $settingsError) }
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
