import SwiftUI
import ConanCore

/// Start/stop the main project (with optional tags); shows its live elapsed
/// time and tags while running.
struct MainSectionView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @State private var projectInput = ""
    @State private var tagsInput = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("Main project")
            if let main = store.main {
                running(main)
            } else {
                idle
            }
        }
    }

    private func running(_ main: MainSession) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(main.project).font(.headline)
                if main.wasAdopted {
                    Label("started in terminal", systemImage: "terminal")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if !main.tags.isEmpty {
                    Text(main.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(TimeFormat.clock(store.mainElapsed(asOf: ticker.now)))
                    .font(.system(.title2, design: .monospaced))
                    .contentTransition(.numericText())
            }
            Spacer()
            Button("Stop all") { store.stopAll() }
                .buttonStyle(.borderedProminent)
                .tint(.red)
        }
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                CompletingTextField(placeholder: "project name", text: $projectInput,
                                    completion: projectCompletion, onSubmit: start)
                if !store.recentCombos.isEmpty || !store.projects.isEmpty {
                    Menu {
                        if !store.recentCombos.isEmpty {
                            Section("Recent") {
                                ForEach(store.recentCombos) { combo in
                                    Button(combo.display) { startCombo(combo) }
                                }
                            }
                        }
                        if !store.projects.isEmpty {
                            Section("Projects") {
                                ForEach(store.projects, id: \.self) { name in
                                    Button(name) { startCombo(ProjectTags(project: name, tags: [])) }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 28)
                }
                Button("Start", action: start)
                    .buttonStyle(.borderedProminent)
                    .disabled(trimmed.isEmpty)
            }
            CompletingTextField(placeholder: "tags (optional, space-separated)", text: $tagsInput,
                                completion: tagsCompletion, onSubmit: start)
                .font(.caption)
            if let setup = store.lastSetup {
                Button {
                    store.resumeAll()
                } label: {
                    Label(resumeTitle(setup), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
                .font(.caption)
            }
        }
    }

    private func resumeTitle(_ setup: SessionSetup) -> String {
        let sides = setup.sides.count
        let suffix = sides == 0 ? "" : " + \(sides) side\(sides == 1 ? "" : "s")"
        return "Resume \(setup.mainProject)\(suffix)"
    }

    private var projectCompletion: Completion? {
        Completion.project(for: projectInput,
                           candidates: Completion.projectCandidates(recent: store.recentCombos, all: store.projects))
    }

    private var tagsCompletion: Completion? {
        Completion.tags(for: tagsInput,
                        candidates: Completion.tagCandidates(recent: store.recentCombos, project: trimmed))
    }

    private var trimmed: String {
        projectInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func start() {
        guard !trimmed.isEmpty else { return }
        startNamed(trimmed)
    }

    private func startNamed(_ name: String) {
        store.startMain(project: name, tags: Tags.parse(tagsInput))
        projectInput = ""
        tagsInput = ""
    }

    /// Start a remembered project+tags variant from the chooser (its tags are
    /// authoritative — the free-text tags field is ignored).
    private func startCombo(_ combo: ProjectTags) {
        store.startMain(project: combo.project, tags: combo.tags)
        projectInput = ""
        tagsInput = ""
    }
}
