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

    /// Moves the highlight by `delta` through the rows `ids`, by identity, so it
    /// stays on its row when the list reorders. nil is the input line above
    /// the first row (also where a vanished row starts over); moving down
    /// stops at the last row.
    public static func step(_ selected: String?, by delta: Int, in ids: [String]) -> String? {
        guard !ids.isEmpty else { return nil }
        let current = selected.flatMap(ids.firstIndex(of:)) ?? -1
        let next = current + delta
        return next < 0 ? nil : ids[min(next, ids.count - 1)]
    }
}

extension QuickAdd {
    /// The action for picking a history row. Combos skip the parser, so names
    /// that look like quick-add syntax stay intact.
    public static func plan(_ entry: QuickAddHistoryEntry, main: MainSession?, sides: [SideProject]) -> QuickAddAction {
        switch entry {
        case let .resume(setup):
            guard main == nil else { return .invalid(.resumeWhileRunning) }
            return .resumeAll(main: setup.mainProject, sideCount: setup.sides.count)
        case let .combo(combo):
            return planMain(QuickAddInput(project: combo.project, tags: combo.tags, percent: nil), main: main, sides: sides)
        }
    }

    /// The action for picking a history row as a side project, at the
    /// percentage `memory` suggests. nil for rows without a side variant (resume).
    public static func planAsSide(_ entry: QuickAddHistoryEntry, memory: SidePercentMemory,
                                  main: MainSession?, sides: [SideProject]) -> QuickAddAction? {
        guard case let .combo(combo) = entry else { return nil }
        let percent = memory.percent(for: combo.project)
        let input = QuickAddInput(project: combo.project, tags: combo.tags, percent: percent)
        return planSide(input, percent: percent, main: main, sides: sides)
    }
}

@MainActor
extension SessionStore {
    /// The quick-add history rows for what runs right now.
    public func quickAddHistory(limit: Int) -> [QuickAddHistoryEntry] {
        QuickAddHistory.entries(recent: recentCombos, lastSetup: lastSetup, main: main, limit: limit)
    }

    /// What Return does with a history row.
    public func plan(_ entry: QuickAddHistoryEntry) -> QuickAddAction {
        QuickAdd.plan(entry, main: main, sides: sideProjects)
    }

    /// What ⌘Return does with a history row; nil when it has no side variant.
    public func planAsSide(_ entry: QuickAddHistoryEntry) -> QuickAddAction? {
        QuickAdd.planAsSide(entry, memory: sidePercents, main: main, sides: sideProjects)
    }
}
