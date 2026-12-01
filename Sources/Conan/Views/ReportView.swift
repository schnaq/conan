import SwiftUI
import ConanCore

/// Today's committed time per project, from `watson report --day --json`.
struct ReportView: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let report = store.todayReport, !report.projects.isEmpty {
                ReportBody(report: report)
            } else {
                Text("No tracked time today yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.isRunning {
                Text("The current session is written to watson when you stop.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
