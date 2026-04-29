import Foundation

enum ReflectionTheme: String {
    case family
    case rest
    case clarity
    case work
    case startup
    case reminder
    case decision
    case unknown
}

enum ReflectionThemeResolver {
    static func resolveTheme(
        evidenceThoughts: [Thought],
        tags: [String],
        repeatedWords: [String]
    ) -> ReflectionTheme {
        let allTags = tags.map { $0.lowercased() }
        let words = repeatedWords.map { $0.lowercased() }
        let mergedText = evidenceThoughts.map(\.content).joined(separator: " ").lowercased()

        if hasAny(in: allTags + words, terms: ["family", "mom"]) || mergedText.contains("mom") || mergedText.contains("family") {
            return .family
        }
        if hasAny(in: allTags + words, terms: ["rest", "break", "slow", "sleep", "disconnect", "energy"]) || mergedText.contains("rest") || mergedText.contains("break") || mergedText.contains("slow") {
            return .rest
        }
        if hasAny(in: allTags + words, terms: ["clarity", "walking", "walk", "quiet", "focus"]) || mergedText.contains("walk") || mergedText.contains("clear") || mergedText.contains("clarity") {
            return .clarity
        }
        if hasAny(in: allTags + words, terms: ["work", "career", "job"]) || mergedText.contains("work") || mergedText.contains("career") {
            return .work
        }
        if hasAny(in: allTags + words, terms: ["startup", "creativity", "idea", "build"]) || mergedText.contains("startup") || mergedText.contains("build") || mergedText.contains("idea") {
            return .startup
        }
        if hasAny(in: allTags + words, terms: ["reminder", "remember"]) {
            return .reminder
        }
        if hasAny(in: allTags + words, terms: ["decision", "decide"]) {
            return .decision
        }
        return .unknown
    }

    static func themeHints(
        evidenceThoughts: [Thought],
        tags: [String],
        repeatedWords: [String]
    ) -> [String] {
        let theme = resolveTheme(evidenceThoughts: evidenceThoughts, tags: tags, repeatedWords: repeatedWords)
        var hints = [String]()
        if theme != .unknown {
            hints.append(theme.rawValue)
        }
        hints.append(contentsOf: tags.map { $0.lowercased() })
        hints.append(contentsOf: repeatedWords.map { $0.lowercased() })
        return Array(NSOrderedSet(array: hints).array as? [String] ?? []).prefix(6).map { $0 }
    }

    private static func hasAny(in source: [String], terms: [String]) -> Bool {
        terms.contains { term in
            source.contains { $0.contains(term) || term.contains($0) }
        }
    }
}
