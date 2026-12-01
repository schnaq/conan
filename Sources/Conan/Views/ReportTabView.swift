import SwiftUI
import ConanCore

/// The Report tab: today's or a week's committed time, with the range picker,
/// week navigation and refresh in one control row.
struct ReportTabView: View {
    @EnvironmentObject private var store: SessionStore
    @Binding var range: ReportRange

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
}

enum ReportRange {
    case today, week
}

/// ‹ 13.11.–19.11. › navigation between weeks for the week report.
struct WeekNavigator: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        Button { store.shiftWeek(by: -1) } label: {
            Image(systemName: "chevron.left")
        }
        .help("Previous week")
        Text(weekLabel)
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        Button { store.shiftWeek(by: 1) } label: {
            Image(systemName: "chevron.right")
        }
        .disabled(store.weekOffset == 0)
        .help("Next week")
    }

    /// "13.11.–19.11." from the report's timespan (`to` is exclusive).
    private var weekLabel: String {
        guard let report = store.weekReport else { return "" }
        let iso = ISO8601DateFormatter()
        guard let from = iso.date(from: report.timespan.from),
              let to = iso.date(from: report.timespan.to)
        else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM."
        let lastDay = to.addingTimeInterval(-86_400)
        return "\(formatter.string(from: from))–\(formatter.string(from: lastDay))"
    }
}

