import Foundation

/// The percentages side projects last ran at, so picking a project as a side
/// project again can start where it left off. watson frames only keep the
/// accrued time, so Conan remembers these itself (in `state.json`).
public struct SidePercentMemory: Codable, Equatable, Sendable {
    /// Used before any side project ever ran; also the popover's default.
    public static let defaultPercent = 0.10

    /// Last percentage per project, keyed case-insensitively (like quick-add
    /// matches running projects).
    public private(set) var byProject: [String: Double]
    /// The percentage the user picked most recently for any side project.
    public private(set) var lastPercent: Double?

    public init(byProject: [String: Double] = [:], lastPercent: Double? = nil) {
        self.byProject = byProject
        self.lastPercent = lastPercent
    }

    /// Memory for a state written before percentages were remembered: the
    /// sides that ran last, in order, so the final one counts as most recent.
    public static func seeded(from sides: [SessionSetup.Side]) -> SidePercentMemory {
        sides.reduce(SidePercentMemory()) { $0.recording(project: $1.name, percent: $1.percent) }
    }

    /// The project's own last percentage, else the last one used for any side
    /// project, else `defaultPercent`.
    public func percent(for project: String) -> Double {
        byProject[Self.key(project)] ?? lastPercent ?? Self.defaultPercent
    }

    /// A copy that remembers `percent` for `project`.
    public func recording(project: String, percent: Double) -> SidePercentMemory {
        var byProject = self.byProject
        byProject[Self.key(project)] = percent
        return SidePercentMemory(byProject: byProject, lastPercent: percent)
    }

    private static func key(_ project: String) -> String { project.lowercased() }
}
