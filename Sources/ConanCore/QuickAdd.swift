import Foundation

/// One line typed into the quick-add bar: `project +tag +tag [NN%]`, in any
/// order. A percentage makes it a side project. `percent` is a fraction.
public struct QuickAddInput: Equatable, Sendable {
    public let project: String
    public let tags: [String]
    public let percent: Double?
}

/// Why a quick-add line can't be applied.
public enum QuickAddProblem: Error, Equatable, Sendable {
    case missingProject
    case multiplePercents
    case percentOutOfRange
    /// A side project was asked for while nothing runs.
    case needsMain
    /// A side project named like the running main project.
    case sameAsMain
    /// Exactly this is already running.
    case alreadyTracking
}

/// What pressing Return in the quick-add bar will do, given what is running.
public enum QuickAddAction: Equatable, Sendable {
    case start(project: String, tags: [String])
    /// `promotesSide`: `to` currently runs as a side project and is stopped there.
    case switchMain(from: String, to: String, tags: [String], keptSides: Int, promotesSide: Bool)
    case addSide(name: String, percent: Double, tags: [String])
    case updateSide(id: UUID, name: String, fromPercent: Double, percent: Double, tags: [String])
    case invalid(QuickAddProblem)
}

public enum QuickAdd {
    private static let percentRange = 1...100

    /// Splits a line into project words, `+tags` and at most one `NN%`.
    public static func parse(_ text: String) -> Result<QuickAddInput, QuickAddProblem> {
        var projectWords: [Substring] = []
        var tagTokens: [Substring] = []
        var percents: [Int] = []
        for token in text.split(whereSeparator: \.isWhitespace) {
            if token.hasPrefix("+") {
                tagTokens.append(token)
            } else if let percent = percentValue(token) {
                percents.append(percent)
            } else {
                projectWords.append(token)
            }
        }
        guard !projectWords.isEmpty else { return .failure(.missingProject) }
        guard percents.count <= 1 else { return .failure(.multiplePercents) }
        if let percent = percents.first, !percentRange.contains(percent) {
            return .failure(.percentOutOfRange)
        }
        return .success(QuickAddInput(
            project: projectWords.joined(separator: " "),
            tags: Tags.parse(tagTokens.joined(separator: " ")),
            percent: percents.first.map { Double($0) / 100 }
        ))
    }

    /// The action for `text` against the running session.
    public static func plan(_ text: String, main: MainSession?, sides: [SideProject]) -> QuickAddAction {
        switch parse(text) {
        case .failure(let problem):
            return .invalid(problem)
        case .success(let input):
            if let percent = input.percent {
                return planSide(input, percent: percent, main: main, sides: sides)
            }
            return planMain(input, main: main, sides: sides)
        }
    }

    private static func planMain(_ input: QuickAddInput, main: MainSession?, sides: [SideProject]) -> QuickAddAction {
        guard let main else { return .start(project: input.project, tags: input.tags) }
        if main.project == input.project && Set(main.tags) == Set(input.tags) {
            return .invalid(.alreadyTracking)
        }
        let promotesSide = sides.contains { $0.name == input.project }
        return .switchMain(
            from: main.project,
            to: input.project,
            tags: input.tags,
            keptSides: sides.count - (promotesSide ? 1 : 0),
            promotesSide: promotesSide
        )
    }

    private static func planSide(_ input: QuickAddInput, percent: Double, main: MainSession?, sides: [SideProject]) -> QuickAddAction {
        guard let main else { return .invalid(.needsMain) }
        guard main.project != input.project else { return .invalid(.sameAsMain) }
        guard let running = sides.first(where: { $0.name == input.project }) else {
            return .addSide(name: input.project, percent: percent, tags: input.tags)
        }
        if running.percent == percent && Set(running.tags) == Set(input.tags) {
            return .invalid(.alreadyTracking)
        }
        return .updateSide(id: running.id, name: running.name, fromPercent: running.percent,
                           percent: percent, tags: input.tags)
    }

    /// "15%" → 15; nil when the token isn't digits followed by one `%`.
    private static func percentValue(_ token: Substring) -> Int? {
        guard token.hasSuffix("%") else { return nil }
        let digits = token.dropLast()
        guard !digits.isEmpty, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber) else { return nil }
        return Int(digits)
    }
}

@MainActor
extension SessionStore {
    /// Applies a planned quick-add action. Invalid actions do nothing.
    public func perform(_ action: QuickAddAction) {
        switch action {
        case let .start(project, tags):
            startMain(project: project, tags: tags)
        case let .switchMain(_, to, tags, _, _):
            switchMain(project: to, tags: tags)
        case let .addSide(name, percent, tags):
            addSide(project: name, percent: percent, tags: tags)
        case let .updateSide(id, _, _, percent, tags):
            updateSide(id, percent: percent, tags: tags)
        case .invalid:
            break
        }
    }
}
