import Foundation

/// One row under the quick-add line: resume the last stopped setup, or start
/// a recently used project+tags variant.
public enum QuickAddHistoryEntry: Equatable, Identifiable, Sendable {
    case resume(SessionSetup)
    case combo(ProjectTags)

    public var id: String {
        switch self {
        case .resume: return "resume"
        case let .combo(combo): return combo.id
        }
    }
}

public enum QuickAddHistory {
    /// The rows to show under the quick-add line, at most `limit`. Resume is
    /// only offered while idle, and the variant that already runs is left out.
    public static func entries(recent: [ProjectTags], lastSetup: SessionSetup?,
                               main: MainSession?, limit: Int) -> [QuickAddHistoryEntry] {
        guard let main else {
            let resume = lastSetup.map { [QuickAddHistoryEntry.resume($0)] } ?? []
            let combos = RecentCombos.excludingResumed(recent, setup: lastSetup).map(QuickAddHistoryEntry.combo)
            return Array((resume + combos).prefix(limit))
        }
        let running = ProjectTags(project: main.project, tags: main.tags.sorted())
        return Array(recent.filter { $0.id != running.id }.map(QuickAddHistoryEntry.combo).prefix(limit))
    }

    /// Moves the highlighted row by `delta`. nil is the input line above the
    /// first row; moving down stops at the last row.
    public static func step(_ selection: Int?, by delta: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let next = (selection ?? -1) + delta
        return next < 0 ? nil : min(next, count - 1)
    }
}

extension QuickAdd {
    /// The action for picking a history row. Combos skip the parser, so names
    /// that look like quick-add syntax stay intact.
    public static func plan(_ entry: QuickAddHistoryEntry, main: MainSession?, sides: [SideProject]) -> QuickAddAction {
        switch entry {
        case let .resume(setup):
            guard main == nil else { return .invalid(.alreadyTracking) }
            return .resumeAll(main: setup.mainProject, sideCount: setup.sides.count)
        case let .combo(combo):
            return planMain(QuickAddInput(project: combo.project, tags: combo.tags, percent: nil), main: main, sides: sides)
        }
    }
}
