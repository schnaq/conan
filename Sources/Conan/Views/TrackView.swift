import SwiftUI
import ConanCore

/// Unsent input on the Track tab. Owned by the popover root so it survives a
/// visit to the Report tab.
struct TrackDraft {
    var project = ""
    var tags = ""
    var isAddingSide = false
    var sideName = ""
    var sidePercent = SidePercentMemory.defaultPercent * 100
    var sideTags = ""
}

/// The Track tab: timer card on top, then one-click recent sessions (idle) or
/// the side projects (running), and today's total as a way into the report.
struct TrackView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @Binding var tab: PopoverTab
    @Binding var draft: TrackDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimerCardView(draft: $draft)
            if store.isRunning {
                SideProjectsView(draft: $draft)
            } else {
                RecentSessionsView()
            }
            Divider()
            HoverRow(action: { tab = .report }) {
                Text("Today")
                Spacer()
                Text(TimeFormat.human(todayTotal))
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.secondary)
            .help("Open the report")
        }
    }

    /// Committed time today plus the running session (main and sides), so the
    /// total doesn't lag behind the timer above it.
    private var todayTotal: TimeInterval {
        let committed = store.todayReport?.time ?? 0
        let sides = store.sideProjects.reduce(0) { $0 + store.sideAccrued($1, asOf: ticker.now) }
        return committed + store.mainElapsed(asOf: ticker.now) + sides
    }
}
