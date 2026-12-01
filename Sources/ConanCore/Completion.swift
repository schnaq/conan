import Foundation

/// Inline (ghost-text) completion for the project and tags fields: the best
/// remembered name that extends what the user typed. Matching is anchored and
/// case-insensitive; accepting uses the candidate's own casing.
public struct Completion: Equatable, Sendable {
    /// The whole field value after accepting.
    public let completed: String
    /// The not-yet-typed tail, shown as ghost text after the input.
    public let remainder: String

    public init(completed: String, remainder: String) {
        self.completed = completed
        self.remainder = remainder
    }

    /// First candidate that strictly extends `input`.
    public static func project(for input: String, candidates: [String]) -> Completion? {
        guard let (candidate, remainder) = extend(input, candidates) else { return nil }
        return Completion(completed: candidate, remainder: remainder)
    }

    /// Completes the last tag token (caret assumed at the end), skipping tags
    /// already in the field. A leading `+` on the token is kept.
    public static func tags(for input: String, candidates: [String]) -> Completion? {
        let tokenStart = input.lastIndex(where: Tags.isSeparator).map(input.index(after:)) ?? input.startIndex
        var token = input[tokenStart...]
        while token.hasPrefix("+") { token = token.dropFirst() }
        let present = Set(Tags.parse(String(input[..<tokenStart])).map { $0.lowercased() })
        let fresh = candidates.filter { !present.contains($0.lowercased()) }
        guard let (candidate, remainder) = extend(String(token), fresh) else { return nil }
        return Completion(completed: input[..<token.startIndex] + candidate, remainder: remainder)
    }

    /// Recently used projects first, then every known project.
    public static func projectCandidates(recent: [ProjectTags], all: [String]) -> [String] {
        unique(recent.map(\.project) + all)
    }

    /// Recent tags, those used with `project` first.
    public static func tagCandidates(recent: [ProjectTags], project: String) -> [String] {
        let own = recent.filter { $0.project == project }.flatMap(\.tags)
        return unique(own + recent.flatMap(\.tags))
    }

    private static func extend(_ prefix: String, _ candidates: [String]) -> (String, String)? {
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
