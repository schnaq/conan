import SwiftUI
import ConanCore

/// The quick-add bar: what's running on top, one input line, a preview of
/// what Return will do (so a switch never happens unannounced), and recent
/// projects to pick with the arrow keys (⌘Return adds the pick as a side project).
struct QuickAddView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    let onDone: () -> Void

    private static let historyLimit = 5

    @State private var text = ""
    /// The highlighted history row; nil while the input line is in charge.
    @State private var selection: Int?
    @State private var historyKeys = HistoryKeyMonitor()
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            running
            Divider()
            CompletingTextField(placeholder: "project +tag +tag", text: $text,
                                completion: completion, onSubmit: submit)
                .focused($isFocused)
                .controlSize(.large)
            // The panel is sized when it opens, so the preview always takes
            // two lines instead of growing while typing.
            VStack(alignment: .leading, spacing: 4) {
                preview
                    .lineLimit(2, reservesSpace: true)
                sideOption
            }
            .font(.callout)
            history
        }
        .padding(14)
        .frame(width: 460, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear {
            isFocused = true
            historyKeys.install(
                selection: $selection,
                rowCount: { [store] in Self.historyEntries(of: store).count },
                onCommandReturn: { [store, onDone] index in Self.applyAsSide(row: index, store: store, onDone: onDone) }
            )
        }
        .onDisappear { historyKeys.remove() }
        .onChange(of: text) { _ in selection = nil }   // typing takes over again
        .onChange(of: historyEntries.count) { count in
            if let selected = selection, selected >= count { selection = nil }
        }
        .onExitCommand(perform: onDone)
    }

    // MARK: - Running session

    @ViewBuilder private var running: some View {
        if let main = store.main {
            VStack(alignment: .leading, spacing: 4) {
                row(icon: "circle.fill", name: main.project, percent: nil, tags: main.tags,
                    elapsed: store.mainElapsed(asOf: ticker.now))
                ForEach(store.sideProjects) { side in
                    row(icon: "arrow.turn.down.right", name: side.name, percent: side.percent, tags: side.tags,
                        elapsed: store.sideAccrued(side, asOf: ticker.now))
                        .padding(.leading, 8)
                }
            }
        } else {
            Text("Not tracking").foregroundStyle(.secondary)
        }
    }

    private func row(icon: String, name: String, percent: Double?, tags: [String], elapsed: TimeInterval) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(percent == nil ? Color.green : .secondary)
            Text(name).lineLimit(1)
            if let percent {
                Text(Self.percentText(percent)).foregroundStyle(.secondary).monospacedDigit()
            }
            Text(Tags.hashtags(tags)).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Text(TimeFormat.clockSeconds(elapsed)).monospacedDigit().foregroundStyle(.secondary)
        }
    }

    // MARK: - History

    private var historyEntries: [QuickAddHistoryEntry] { Self.historyEntries(of: store) }

    private static func historyEntries(of store: SessionStore) -> [QuickAddHistoryEntry] {
        QuickAddHistory.entries(recent: store.recentCombos, lastSetup: store.lastSetup,
                                main: store.main, limit: historyLimit)
    }

    private var selectedEntry: QuickAddHistoryEntry? {
        guard let selection, historyEntries.indices.contains(selection) else { return nil }
        return historyEntries[selection]
    }

    @ViewBuilder private var history: some View {
        let entries = historyEntries
        if !entries.isEmpty {
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    historyRow(entry, isSelected: index == selection)
                        .contentShape(Rectangle())
                        .onTapGesture { apply(QuickAdd.plan(entry, main: store.main, sides: store.sideProjects)) }
                }
            }
        }
    }

    private func historyRow(_ entry: QuickAddHistoryEntry, isSelected: Bool) -> some View {
        let (icon, title, detail): (String, String, String) = {
            switch entry {
            case let .resume(setup): return ("arrow.counterclockwise", setup.mainProject, setup.resumeSummary)
            case let .combo(combo): return ("clock.arrow.circlepath", combo.project, Tags.hashtags(combo.tags))
            }
        }()
        return HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text(title).lineLimit(1)
            Text(detail).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(Color.accentColor.opacity(isSelected ? 0.25 : 0), in: RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Side project option

    private static func sideAction(for entry: QuickAddHistoryEntry, store: SessionStore) -> QuickAddAction? {
        QuickAdd.planAsSide(entry, memory: store.sidePercents, main: store.main, sides: store.sideProjects)
    }

    /// What ⌘Return does with the selected row; a key hint while history is shown.
    /// Only takes space when there is history to pick from.
    @ViewBuilder private var sideOption: some View {
        if !historyEntries.isEmpty {
            Group {
                if let selectedEntry, let side = Self.sideAction(for: selectedEntry, store: store) {
                    let (icon, message, isValid) = Self.describe(side)
                    Label("⌘↩ \(message)", systemImage: icon)
                        .foregroundStyle(isValid ? Color.secondary : .orange)
                } else {
                    Text("↑↓ picks a recent project · ↩ starts it · ⌘↩ adds it as a side project")
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
        }
    }

    /// ⌘Return on a history row: add it as a side project, or beep when it can't be.
    private static func applyAsSide(row: Int, store: SessionStore, onDone: () -> Void) {
        let entries = historyEntries(of: store)
        guard entries.indices.contains(row),
              let action = sideAction(for: entries[row], store: store)
        else {
            NSSound.beep()
            return
        }
        if case .invalid = action {
            NSSound.beep()
            return
        }
        store.perform(action)
        onDone()
    }

    // MARK: - Preview

    private var action: QuickAddAction {
        if let selectedEntry {
            return QuickAdd.plan(selectedEntry, main: store.main, sides: store.sideProjects)
        }
        return QuickAdd.plan(text, main: store.main, sides: store.sideProjects)
    }

    @ViewBuilder private var preview: some View {
        if selectedEntry == nil && text.trimmingCharacters(in: .whitespaces).isEmpty {
            Text("Add 15% for a side project · -name stops it · Return applies · Esc closes")
                .foregroundStyle(.secondary)
        } else {
            let (icon, message, isValid) = Self.describe(action)
            Label(message, systemImage: icon)
                .foregroundStyle(isValid ? Color.primary : .orange)
        }
    }

    static func describe(_ action: QuickAddAction) -> (icon: String, message: String, isValid: Bool) {
        switch action {
        case let .start(project, tags):
            return ("play.fill", "Start \(withTags(project, tags))", true)
        case let .switchMain(from, to, tags, keptSides, promotesSide):
            var parts = [from == to
                ? "Restart \(withTags(to, tags)) · time so far is saved"
                : "Switch \(from) → \(withTags(to, tags)) · \(from)'s time is saved"]
            if promotesSide { parts.append("\(to) stops as a side project") }
            if keptSides > 0 { parts.append(keptSides == 1 ? "1 side keeps running" : "\(keptSides) sides keep running") }
            return ("arrow.left.arrow.right", parts.joined(separator: " · "), true)
        case let .addSide(name, percent, tags):
            return ("plus", "Add side project \(withTags(name, tags)) at \(percentText(percent))", true)
        case let .updateSide(_, name, fromPercent, percent, tags):
            return ("slider.horizontal.3",
                    "Update \(name): \(percentText(fromPercent)) → \(percentText(percent)) \(Tags.hashtags(tags))", true)
        case let .stopSide(_, name):
            return ("stop.fill", "Stop side project \(name) · its time is saved", true)
        case let .stopAll(main, sideCount):
            return ("stop.fill", "Stop all: \(QuickAdd.stopAllSummary(main: main, sideCount: sideCount)) · Resume brings them back", true)
        case let .resumeAll(main, sideCount):
            return ("arrow.counterclockwise", "Resume \(QuickAdd.stopAllSummary(main: main, sideCount: sideCount))", true)
        case let .invalid(problem):
            return ("exclamationmark.triangle", message(for: problem), false)
        }
    }

    private static func message(for problem: QuickAddProblem) -> String {
        switch problem {
        case .missingProject: return "Type a project name"
        case .multiplePercents: return "Use only one percentage"
        case .percentOutOfRange: return "Percentage must be between 1% and 100%"
        case .needsMain: return "Start a main project before adding a side project"
        case .sameAsMain: return "That's already the main project"
        case .alreadyTracking: return "Already tracking exactly this"
        case let .notRunning(name): return "\(name) isn't running"
        case .nothingToStop: return "Nothing to stop"
        }
    }

    private static func withTags(_ name: String, _ tags: [String]) -> String {
        tags.isEmpty ? name : "\(name) \(Tags.hashtags(tags))"
    }

    private static func percentText(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    // MARK: - Input

    private var completion: Completion? {
        Completion.quickAdd(for: text, recent: store.recentCombos, all: store.projects,
                            running: [store.main?.project].compactMap { $0 } + store.sideProjects.map(\.name))
    }

    private func submit() {
        apply(action)
    }

    private func apply(_ action: QuickAddAction) {
        if case .invalid = action { return }
        store.perform(action)
        onDone()
    }
}
