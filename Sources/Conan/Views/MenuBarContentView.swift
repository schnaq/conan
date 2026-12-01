import SwiftUI
import ConanCore

/// Root of the menu-bar popover.
struct MenuBarContentView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var reportRange: ReportRange = .today

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Conan").font(.headline)
                Spacer()
                Text("time tracker").font(.caption).foregroundStyle(.secondary)
            }

            if !store.watsonAvailable {
                watsonMissing
            } else {
                MainSectionView()
                if store.isRunning {
                    Divider()
                    SideProjectsView()
                }
                Divider()
                Picker("", selection: $reportRange) {
                    Text("Today").tag(ReportRange.today)
                    Text("Week").tag(ReportRange.week)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if reportRange == .today {
                    ReportView()
                } else {
                    WeekReportView()
                }
            }

            if let error = store.lastError {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }

            Divider()
            HStack {
                Spacer()
                SettingsMenu()
            }
        }
        .padding(14)
        .frame(width: 320)
        .onAppear {
            store.reconcile()   // reflect a terminal `watson start`/`stop` right away
            store.refreshProjects()
            store.refreshReport()
        }
    }

    private enum ReportRange {
        case today, week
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
