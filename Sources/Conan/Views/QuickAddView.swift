import SwiftUI
import ConanCore

/// The quick-add bar: what's running on top, one input line, and a preview of
/// what Return will do, so a switch never happens unannounced.
struct QuickAddView: View {
    @EnvironmentObject private var store: SessionStore
    @EnvironmentObject private var ticker: Ticker
    let onDone: () -> Void

    @State private var text = ""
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
        }
        .padding(14)
        .frame(width: 460, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear { isFocused = true }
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

    // MARK: - Preview

    private var action: QuickAddAction {
        QuickAdd.plan(text, main: store.main, sides: store.sideProjects)
    }

    @ViewBuilder private var preview: some View {
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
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
        let action = self.action
        if case .invalid = action { return }
        store.perform(action)
        onDone()
    }
}
