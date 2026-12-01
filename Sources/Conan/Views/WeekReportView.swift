import SwiftUI
import ConanCore

/// Weekly committed time per project (ISO week, Monday-start) — made for
/// transferring totals into other tools by hand.
struct WeekReportView: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let report = store.weekReport, !report.projects.isEmpty {
                ReportBody(report: report)
            } else if store.weekReport == nil {
                Text("Loading…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("No tracked time this week.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { store.refreshWeekReport() }
    }
}
