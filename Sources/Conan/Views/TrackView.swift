import SwiftUI
import ConanCore

/// The Track tab: timer card on top, then one-click recent sessions (idle) or
/// the side projects (running), and today's total as a way into the report.
struct TrackView: View {
    @EnvironmentObject private var store: SessionStore
    @Binding var tab: PopoverTab

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MainSectionView()
            if store.isRunning {
                SideProjectsView()
            } else {
                RecentSessionsView()
            }
            Divider()
            HoverRow(action: { tab = .report }) {
                Text("Today")
                Spacer()
                Text(TimeFormat.human(store.todayReport?.time ?? 0))
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.secondary)
            .help("Open the report")
        }
    }
}
