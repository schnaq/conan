import SwiftUI
import ConanCore

/// One-click starts while idle: resume the last session (main + sides), the
/// most recent project+tags variants, and a menu with everything else.
struct RecentSessionsView: View {
    @EnvironmentObject private var store: SessionStore

    private static let visibleCombos = 3

    var body: some View {
        if store.lastSetup != nil || !combos.isEmpty || !store.projects.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    SectionHeader("Recent")
                    Spacer()
                    moreMenu
                }
                .padding(.bottom, 2)
                if let setup = store.lastSetup {
                    HoverRow(action: store.resumeAll) {
                        rowLabel(
                            icon: "arrow.counterclockwise",
                            title: setup.mainProject,
                            detail: resumeDetail(setup)
                        )
                    }
                }
                ForEach(combos.prefix(Self.visibleCombos)) { combo in
                    HoverRow(action: { start(combo) }) {
                        rowLabel(
                            icon: "play.fill",
                            title: combo.project,
                            detail: combo.tags.map { "#\($0)" }.joined(separator: " ")
                        )
                    }
                }
            }
        }
    }

    /// Recent variants, minus the one the resume row already covers (a resume
    /// with sides differs from starting that project alone, so both stay).
    private var combos: [ProjectTags] {
        guard let setup = store.lastSetup, setup.sides.isEmpty else { return store.recentCombos }
        let resumed = ProjectTags(project: setup.mainProject, tags: setup.mainTags.sorted())
        return store.recentCombos.filter { $0.id != resumed.id }
    }

    private func rowLabel(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).lineLimit(1)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
    }

    @ViewBuilder
    private var moreMenu: some View {
        let olderCombos = combos.dropFirst(Self.visibleCombos)
        if !olderCombos.isEmpty || !store.projects.isEmpty {
            Menu {
                if !olderCombos.isEmpty {
                    Section("Recent") {
                        ForEach(Array(olderCombos)) { combo in
                            Button(combo.display) { start(combo) }
                        }
                    }
                }
                if !store.projects.isEmpty {
                    Section("Projects") {
                        ForEach(store.projects, id: \.self) { name in
                            Button(name) { start(ProjectTags(project: name, tags: [])) }
                        }
                    }
                }
            } label: {
                Text("All projects").font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private func resumeDetail(_ setup: SessionSetup) -> String {
        let sides = setup.sides.count
        let tags = setup.mainTags.map { "#\($0)" }.joined(separator: " ")
        let sidesText = sides == 0 ? "" : "+ \(sides) side\(sides == 1 ? "" : "s")"
        let detail = [tags, sidesText].filter { !$0.isEmpty }.joined(separator: " ")
        return detail.isEmpty ? "Resume last session" : "Resume · \(detail)"
    }

    private func start(_ combo: ProjectTags) {
        store.startMain(project: combo.project, tags: combo.tags)
    }
}
