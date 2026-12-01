import SwiftUI
import ConanCore

/// Side projects of the running session: each shows its percentage, live
/// accrued time and tags and can be stopped individually; "Add side project"
/// expands into the form for a new one.
struct SideProjectsView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    @State private var isAdding = false
    @State private var newName = ""
    @State private var newPercent = 10.0
    @State private var newTags = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionHeader("Side projects")
                .padding(.bottom, 2)

            ForEach(store.sideProjects) { side in
                row(side)
            }

            if isAdding {
                addForm
            } else {
                HoverRow(action: { isAdding = true }) {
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
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                }
                if !side.tags.isEmpty {
                    Text(side.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            Text(TimeFormat.clockSeconds(store.sideAccrued(side, asOf: ticker.now)))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button { store.stopSide(side.id) } label: {
                Image(systemName: "stop.fill")
                    .frame(width: 22, height: 22, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Stop \(side.name)")
        }
        .frame(minHeight: HoverRow<EmptyView>.minContentHeight)
        .padding(.vertical, 4)
        .padding(.horizontal, HoverRow<EmptyView>.horizontalPadding)
    }

    private var addForm: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                TextField("Project", text: $newName)
                    .focused($isNameFocused)
                    .onAppear { isNameFocused = true }
                    .onSubmit(add)
                percentField
            }
            HStack(spacing: 6) {
                TextField("Tags", text: $newTags)
                    .onSubmit(add)
                    .help("Optional, space-separated")
                Button("Cancel") { isAdding = false }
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
            TextField("", value: $newPercent, format: .number)
                .frame(width: 34)
                .multilineTextAlignment(.trailing)
            Text("%").foregroundStyle(.secondary)
            Stepper("", value: $newPercent, in: 1...100, step: 5)
                .labelsHidden()
        }
    }

    private var trimmedName: String {
        newName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func add() {
        guard !trimmedName.isEmpty, newPercent > 0 else { return }
        store.addSide(project: trimmedName, percent: newPercent / 100.0, tags: Tags.parse(newTags))
        newName = ""
        newTags = ""
        isAdding = false
    }
}
