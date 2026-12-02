import Foundation

/// Parse free-text tag input into clean watson tags.
public enum Tags {
    /// Splits on spaces, commas, tabs, and newlines; strips a leading `+`
    /// (watson style) or `#` (how Conan shows tags); trims, drops empties, and de-duplicates while preserving
    /// order. "+meeting, review review" → ["meeting", "review"].
    public static func parse(_ input: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for token in input.split(whereSeparator: isSeparator) {
            let tag = String(droppingPlus(token)).trimmingCharacters(in: .whitespaces)
            guard !tag.isEmpty, !seen.contains(tag) else { continue }
            seen.insert(tag)
            result.append(tag)
        }
        return result
    }

    /// "#review #backend" for display next to a project name ("" when untagged).
    public static func hashtags(_ tags: [String]) -> String {
        tags.map { "#\($0)" }.joined(separator: " ")
    }

    /// A token without its leading `+` (watson style) or `#` signs.
    static func droppingPlus(_ token: Substring) -> Substring {
        token.drop(while: isTagPrefix)
    }

    /// `+review` and `#review` both mean the tag "review".
    public static func isTagPrefix(_ c: Character) -> Bool {
        c == "+" || c == "#"
    }

    /// Characters that separate tags in free-text input.
    public static func isSeparator(_ c: Character) -> Bool {
        c == " " || c == "," || c == "\n" || c == "\t"
    }
}
