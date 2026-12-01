import SwiftUI
import ConanCore

/// Side projects of the running session: each shows its percentage, live
/// accrued time and tags and can be stopped individually; "Add side project"
/// expands into the form for a new one.
struct SideProjectsView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @Binding var draft: TrackDraft
    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionHeader("Side projects")
                .padding(.bottom, 2)

            ForEach(store.sideProjects) { side in
                row(side)
            }

            if draft.isAddingSide {
                addForm
            } else {
                HoverRow(action: { draft.isAddingSide = true }) {
                    Text("Add side project")
                    Spacer()
                    Image(systemName: "plus")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ side: SideProject) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(side.name).lineLimit(1)
                    Text("\(Int((side.percent * 100).rounded()))%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                }
                if !side.tags.isEmpty {
                    Text(Tags.hashtags(side.tags))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            Text(TimeFormat.clockSeconds(store.sideAccrued(side, asOf: ticker.now)))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
            Button { store.stopSide(side.id) } label: {
                Image(systemName: "stop.fill")
                    .frame(width: 22, height: 22, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Stop \(side.name)")
        }
        .rowChrome()
    }

    private var addForm: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                CompletingTextField(placeholder: "Project", text: $draft.sideName,
                                    completion: nameCompletion, onSubmit: add)
                    .focused($isNameFocused)
                    .onAppear { isNameFocused = true }
                percentField
            }
            HStack(spacing: 6) {
                CompletingTextField(placeholder: "Tags (optional)", text: $draft.sideTags,
                                    completion: tagsCompletion, onSubmit: add)
                    .help("Space-separated")
                Button("Cancel") { draft.isAddingSide = false }
                    .keyboardShortcut(.cancelAction)
                Button("Add", action: add)
                    .disabled(trimmedName.isEmpty)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(.top, 4)
    }

    private var percentField: some View {
        HStack(spacing: 2) {
            TextField("", value: $draft.sidePercent, format: .number)
                .frame(width: 34)
                .multilineTextAlignment(.trailing)
            Text("%").foregroundStyle(.secondary)
            Stepper("", value: $draft.sidePercent, in: 1...100, step: 5)
                .labelsHidden()
        }
    }

    private var nameCompletion: Completion? {
        Completion.project(for: draft.sideName, recent: store.recentCombos, all: store.projects)
    }

    private var tagsCompletion: Completion? {
        Completion.tags(for: draft.sideTags, recent: store.recentCombos, project: trimmedName)
    }

    private var trimmedName: String {
        draft.sideName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func add() {
        guard !trimmedName.isEmpty, draft.sidePercent > 0 else { return }
        store.addSide(
            project: trimmedName,
            percent: draft.sidePercent / 100.0,
            tags: Tags.parse(draft.sideTags)
        )
        draft.sideName = ""
        draft.sideTags = ""
        draft.isAddingSide = false
    }
}
