import AppKit
import SwiftUI
import ConanCore

/// The quick-add bar: what's running on top, one input line, a preview of
/// what Return will do (so a switch never happens unannounced), and recent
/// projects to pick with the arrow keys.
struct QuickAddView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    let onDone: () -> Void

    private static let historyLimit = 5

    @State private var text = ""
    /// The highlighted history row; nil while the input line is in charge.
    @State private var selection: Int?
    @State private var arrowKeys = ArrowKeyMonitor()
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
            preview
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
            history
        }
        .padding(14)
        .frame(width: 460, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear {
            isFocused = true
            arrowKeys.install(selection: $selection) { [store] in Self.historyEntries(of: store).count }
        }
        .onDisappear { arrowKeys.remove() }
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

    // MARK: - Preview

    private var action: QuickAddAction {
        if let selectedEntry {
            return QuickAdd.plan(selectedEntry, main: store.main, sides: store.sideProjects)
        }
        return QuickAdd.plan(text, main: store.main, sides: store.sideProjects)
    }

    @ViewBuilder private var preview: some View {
        if selectedEntry == nil && text.trimmingCharacters(in: .whitespaces).isEmpty {
            Text("Add 15% for a side project · -name stops it · ↓ picks a recent one · Esc closes")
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

/// Catches plain Up/Down in the quick-add panel before the text field does,
/// so the history rows can be picked while typing focus stays in the field.
/// Arrows that move nothing pass through to the field.
@MainActor
private final class ArrowKeyMonitor {
    private static let downKeyCode: UInt16 = 125   // kVK_DownArrow
    private static let upKeyCode: UInt16 = 126     // kVK_UpArrow
    private static let modifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    private var monitor: Any?
    private var selection: Binding<Int?>?
    private var rowCount: (() -> Int)?

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    func install(selection: Binding<Int?>, rowCount: @escaping () -> Int) {
        self.selection = selection
        self.rowCount = rowCount
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let delta = Self.delta(for: event) else { return event }
            return self.move(by: delta) ? nil : event
        }
    }

    /// +1 for a plain Down and -1 for a plain Up in the quick-add panel.
    private static func delta(for event: NSEvent) -> Int? {
        guard event.window is QuickAddPanel,
              event.modifierFlags.intersection(modifiers).isEmpty
        else { return nil }
        switch event.keyCode {
        case downKeyCode: return 1
        case upKeyCode: return -1
        default: return nil
        }
    }

    /// Whether the highlighted row changed.
    private func move(by delta: Int) -> Bool {
        guard let selection, let rowCount else { return false }
        let next = QuickAddHistory.step(selection.wrappedValue, by: delta, count: rowCount())
        guard next != selection.wrappedValue else { return false }
        selection.wrappedValue = next
        return true
    }

    func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
