import SwiftUI
import ConanCore

/// The timer card: start the main project (with optional tags) when idle;
/// shows its name, tags and live elapsed time while running.
struct TimerCardView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @Binding var draft: TrackDraft

    var body: some View {
        VStack(spacing: 8) {
            if let main = store.main {
                running(main)
            } else {
                idle
            }
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        // A session can also start from a recent row or the terminal; once one
        // runs, the typed project is stale.
        .onChange(of: store.isRunning) { isRunning in
            guard isRunning else { return }
            draft.project = ""
            draft.tags = ""
        }
    }

    @ViewBuilder
    private func running(_ main: MainSession) -> some View {
        VStack(spacing: 2) {
            Text(main.project)
                .font(.headline)
                .lineLimit(1)
            if !main.tags.isEmpty {
                Text(Tags.hashtags(main.tags))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if main.wasAdopted {
                Label("started in terminal", systemImage: "terminal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            timerLabel(store.mainElapsed(asOf: ticker.now))
        }
        Button(action: store.stopAll) {
            Text("Stop all").frame(maxWidth: .infinity)
        }
        .controlSize(.large)
    }

    @ViewBuilder
    private var idle: some View {
        VStack(spacing: 2) {
            Text("Not tracking")
                .font(.caption)
                .foregroundStyle(.secondary)
            timerLabel(0)
                .foregroundStyle(.secondary)
        }
        HStack(spacing: 6) {
            CompletingTextField(placeholder: "Project", text: $draft.project,
                                completion: projectCompletion, onSubmit: start)
            CompletingTextField(placeholder: "Tags (optional)", text: $draft.tags,
                                completion: tagsCompletion, onSubmit: start)
                .help("Space-separated")
        }
        Button(action: start) {
            Text("Start").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(trimmed.isEmpty)
    }

    private func timerLabel(_ elapsed: TimeInterval) -> some View {
        Text(TimeFormat.clockSeconds(elapsed))
            .font(.system(size: 34, weight: .medium))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    private var projectCompletion: Completion? {
        Completion.project(for: draft.project, recent: store.recentCombos, all: store.projects)
    }

    private var tagsCompletion: Completion? {
        Completion.tags(for: draft.tags, recent: store.recentCombos, project: trimmed)
    }

    private var trimmed: String {
        draft.project.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func start() {
        guard !trimmed.isEmpty else { return }
        store.startMain(project: trimmed, tags: Tags.parse(draft.tags))
    }
}
