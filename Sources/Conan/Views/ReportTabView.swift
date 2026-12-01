import SwiftUI
import ConanCore

/// The Report tab: today's or a week's committed time, with the range picker,
/// week navigation and refresh in one control row.
struct ReportTabView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var range: ReportRange = .today

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Picker("", selection: $range) {
                    Text("Today").tag(ReportRange.today)
                    Text("Week").tag(ReportRange.week)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
                Spacer()
                if range == .week {
                    WeekNavigator()
                }
                Button(action: refresh) {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh")
            }
            .buttonStyle(.borderless)

            if range == .today {
                ReportView()
            } else {
                WeekReportView()
            }
        }
    }

    private func refresh() {
        if range == .today {
            store.refreshReport()
        } else {
            store.refreshWeekReport()
        }
    }

    private enum ReportRange {
        case today, week
    }
}
