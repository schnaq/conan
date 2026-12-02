import Foundation

/// Inline (ghost-text) completion for the project and tags fields: the best
/// remembered name that extends what the user typed. Matching is anchored and
/// case-insensitive; accepting uses the candidate's own casing.
public struct Completion: Equatable, Sendable {
    /// The whole field value after accepting.
    public let completed: String
    /// The not-yet-typed tail, shown as ghost text after the input.
    public let remainder: String

    init(completed: String, remainder: String) {
        self.completed = completed
        self.remainder = remainder
    }

    /// Project completion from session history: recent projects first, then all.
    public static func project(for input: String, recent: [ProjectTags], all: [String]) -> Completion? {
        project(for: input, candidates: projectCandidates(recent: recent, all: all))
    }

    /// Tag completion from session history, preferring tags used with `project`.
    public static func tags(for input: String, recent: [ProjectTags], project: String) -> Completion? {
        tags(for: input, candidates: tagCandidates(recent: recent, project: project))
    }

    /// Completion for a quick-add line: the `+tag` or `#tag` being typed, the project
    /// while the line is still just the project name, or a `running` project
    /// after the stop prefix `-`.
    public static func quickAdd(for input: String, recent: [ProjectTags], all: [String],
                                running: [String]) -> Completion? {
        if input.hasPrefix(QuickAdd.stopPrefix) {
            let afterPrefix = input.dropFirst(QuickAdd.stopPrefix.count)
            let name = afterPrefix.drop(while: \.isWhitespace)   // "- docs" works like "-docs"
            guard let match = project(for: String(name), candidates: running) else { return nil }
            let typedPrefix = input[..<name.startIndex]
            return Completion(completed: typedPrefix + match.completed, remainder: match.remainder)
        }
        let lastToken = input.split(whereSeparator: \.isWhitespace).last ?? ""
        let endsInToken = !(input.last?.isWhitespace ?? true)
        if endsInToken, let first = lastToken.first, Tags.isTagPrefix(first) {
            let project = (try? QuickAdd.parse(input).get())?.project ?? ""
            return tags(for: input, recent: recent, project: project)
        }
        guard !input.contains(where: Tags.isTagPrefix), !input.contains("%") else { return nil }
        return project(for: input, recent: recent, all: all)
    }

    /// First candidate that strictly extends `input`.
    static func project(for input: String, candidates: [String]) -> Completion? {
        guard let match = extend(input, candidates) else { return nil }
        return Completion(completed: match.candidate, remainder: match.remainder)
    }

    /// Completes the last tag token (caret assumed at the end), skipping tags
    /// already in the field. Leading `+` signs on the token are kept.
    static func tags(for input: String, candidates: [String]) -> Completion? {
        let tokenStart = input.lastIndex(where: Tags.isSeparator).map(input.index(after:)) ?? input.startIndex
        let token = Tags.droppingPlus(input[tokenStart...])
        let present = Set(Tags.parse(String(input[..<tokenStart])).map { $0.lowercased() })
        let fresh = candidates.filter { !present.contains($0.lowercased()) }
        guard let match = extend(String(token), fresh) else { return nil }
        return Completion(completed: input[..<token.startIndex] + match.candidate, remainder: match.remainder)
    }

    /// Recently used projects first, then every known project.
    static func projectCandidates(recent: [ProjectTags], all: [String]) -> [String] {
        unique(recent.map(\.project) + all)
    }

    /// Recent tags, those used with `project` (any casing) first.
    static func tagCandidates(recent: [ProjectTags], project: String) -> [String] {
        let own = recent.filter { $0.project.caseInsensitiveCompare(project) == .orderedSame }.flatMap(\.tags)
        return unique(own + recent.flatMap(\.tags))
    }

    private static func extend(_ prefix: String, _ candidates: [String]) -> (candidate: String, remainder: String)? {
        guard !prefix.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              // Already a known name: no ghost, so the next Tab moves focus.
              !candidates.contains(where: { $0.caseInsensitiveCompare(prefix) == .orderedSame })
        else { return nil }
        for candidate in candidates {
            guard let range = candidate.range(of: prefix, options: [.anchored, .caseInsensitive]),
                  range.upperBound < candidate.endIndex else { continue }
            return (candidate, String(candidate[range.upperBound...]))
        }
        return nil
    }

    private static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
}
