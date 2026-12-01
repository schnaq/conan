import SwiftUI
import ConanCore

/// The timer card: start the main project (with optional tags) when idle;
/// shows its name, tags and live elapsed time while running.
struct MainSectionView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @State private var projectInput = ""
    @State private var tagsInput = ""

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
        // A session can also start from a recent row; don't keep stale input around.
        .onChange(of: store.isRunning) { _ in
            projectInput = ""
            tagsInput = ""
        }
    }

    @ViewBuilder
    private func running(_ main: MainSession) -> some View {
        VStack(spacing: 2) {
            Text(main.project)
                .font(.headline)
                .lineLimit(1)
            if !main.tags.isEmpty {
                Text(main.tags.map { "#\($0)" }.joined(separator: " "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if main.wasAdopted {
                Label("started in terminal", systemImage: "terminal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            timer(store.mainElapsed(asOf: ticker.now))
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
            timer(0)
                .foregroundStyle(.secondary)
        }
        HStack(spacing: 6) {
            TextField("Project", text: $projectInput)
                .onSubmit(start)
            TextField("Tags", text: $tagsInput)
                .onSubmit(start)
                .help("Optional, space-separated")
        }
        .textFieldStyle(.roundedBorder)
        Button(action: start) {
            Text("Start").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(trimmed.isEmpty)
    }

    private func timer(_ elapsed: TimeInterval) -> some View {
        Text(TimeFormat.clockSeconds(elapsed))
            .font(.system(size: 34, weight: .medium))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    private var trimmed: String {
        projectInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func start() {
        guard !trimmed.isEmpty else { return }
        store.startMain(project: trimmed, tags: Tags.parse(tagsInput))
    }
}
