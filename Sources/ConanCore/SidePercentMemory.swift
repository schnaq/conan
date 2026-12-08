import Foundation

/// The percentages side projects last ran at, so picking a project as a side
/// project again can start where it left off. watson frames only keep the
/// accrued time, so Conan remembers these itself (in `state.json`).
public struct SidePercentMemory: Codable, Equatable, Sendable {
    /// Used before any side project ever ran; matches the popover's default.
    public static let defaultPercent = 0.10

    /// Last percentage per project name.
    public private(set) var byProject: [String: Double]
    /// The percentage of the side project added or changed most recently.
    public private(set) var last: Double?

    public init(byProject: [String: Double] = [:], last: Double? = nil) {
        self.byProject = byProject
        self.last = last
    }

    /// The project's own last percentage, else the last one used for any side
    /// project, else `defaultPercent`.
    public func percent(for project: String) -> Double {
        byProject[project] ?? last ?? Self.defaultPercent
    }

    /// A copy that remembers `percent` for `project`.
    public func recording(project: String, percent: Double) -> SidePercentMemory {
        var byProject = self.byProject
        byProject[project] = percent
        return SidePercentMemory(byProject: byProject, last: percent)
    }
}

extension QuickAdd {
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
