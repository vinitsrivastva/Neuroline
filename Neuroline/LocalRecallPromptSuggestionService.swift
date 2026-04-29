import Foundation

final class LocalRecallPromptSuggestionService: RecallPromptSuggestionService {
    private let thoughtRepository: ThoughtRepository
    private let memoryInsightRepository: MemoryInsightRepository?
    private let memoryLinkRepository: MemoryLinkRepository?

    init(
        thoughtRepository: ThoughtRepository,
        memoryInsightRepository: MemoryInsightRepository?,
        memoryLinkRepository: MemoryLinkRepository?
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryInsightRepository = memoryInsightRepository
        self.memoryLinkRepository = memoryLinkRepository
    }

    func generateSuggestions(limit: Int) async throws -> [RecallPromptSuggestion] {
        let maxLimit = min(max(1, limit), 5)
        var suggestions: [RecallPromptSuggestion] = []

        // A) Reflection insight suggestions (max 2)
        if let memoryInsightRepository {
            let insights = try await memoryInsightRepository.fetchRecentInsights(limit: 4)
            var insightCount = 0
            for insight in insights where insightCount < 2 {
                guard let mapped = mapInsightSuggestion(insight) else { continue }
                suggestions.append(mapped)
                insightCount += 1
            }
        }

        let now = Date()
        let start = Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now.addingTimeInterval(-30 * 24 * 3600)
        let recentThoughts = try await thoughtRepository.fetchThoughts(from: start, to: now)

        // B) Tag-based suggestions (max 2)
        let weakTags: Set<String> = ["thought", "note", "misc", "random"]
        let tagCounts = Dictionary(
            recentThoughts
                .flatMap(\.tags)
                .map { $0.lowercased() }
                .filter { !weakTags.contains($0) }
                .map { ($0, 1) },
            uniquingKeysWith: +
        )
        let topTags = tagCounts.sorted { $0.value > $1.value }.map(\.key)
        var tagCount = 0
        for tag in topTags where tagCount < 2 {
            suggestions.append(suggestionForTag(tag))
            tagCount += 1
        }

        // C) Thought type suggestions (max 2)
        var typeCount = 0
        if recentThoughts.contains(where: { $0.type == .reminder }), typeCount < 2 {
            suggestions.append(makeSuggestion(
                title: "Saved reminders",
                query: "What reminders did I save?",
                reason: "recent reminders exist",
                source: .thoughtType
            ))
            typeCount += 1
        }
        if recentThoughts.contains(where: { $0.type == .idea }), typeCount < 2 {
            suggestions.append(makeSuggestion(
                title: "Recent ideas",
                query: "What ideas have I captured recently?",
                reason: "recent ideas exist",
                source: .thoughtType
            ))
            typeCount += 1
        }
        if recentThoughts.contains(where: { $0.type == .reflection }), typeCount < 2 {
            suggestions.append(makeSuggestion(
                title: "Recent reflections",
                query: "What have I been reflecting on?",
                reason: "recent reflections exist",
                source: .thoughtType
            ))
            typeCount += 1
        }
        if recentThoughts.contains(where: { $0.type == .decision }), typeCount < 2 {
            suggestions.append(makeSuggestion(
                title: "Recent decisions",
                query: "What decisions have I captured?",
                reason: "recent decisions exist",
                source: .thoughtType
            ))
        }

        // D) Memory-link suggestion (max 1)
        if let memoryLinkRepository, !recentThoughts.isEmpty {
            for thought in recentThoughts.prefix(20) {
                let count = try await memoryLinkRepository.countLinks(for: thought.id)
                if count > 0 {
                    suggestions.append(makeSuggestion(
                        title: "Connected memories",
                        query: "Which thoughts are connected?",
                        reason: "linked thoughts exist",
                        source: .memoryLink
                    ))
                    break
                }
            }
        }

        // E) Generic fallbacks
        suggestions.append(contentsOf: genericSuggestions())

        let deduped = dedupeSuggestions(suggestions)
        let final = Array(deduped.prefix(maxLimit))

        #if DEBUG
        let sources = Set(final.map(\.source.rawValue)).sorted().joined(separator: ",")
        print("💡 Recall suggestions generated count=\(final.count) sources=\(sources)")
        if !tagCounts.isEmpty {
            print("💡 Recall top tag counts: \(tagCounts.sorted { $0.value > $1.value }.prefix(4))")
        }
        #endif

        return final
    }

    private func mapInsightSuggestion(_ insight: MemoryInsight) -> RecallPromptSuggestion? {
        switch insight.insightType {
        case .topTheme:
            return makeSuggestion(
                title: "What’s been on my mind?",
                query: "What have I been thinking about most?",
                reason: "top theme insight exists",
                source: .reflectionInsight
            )
        case .embeddingCluster:
            return makeSuggestion(
                title: "Related memory cluster",
                query: "Which memories feel closely related lately?",
                reason: "embedding cluster insight exists",
                source: .reflectionInsight
            )
        case .recurringPattern:
            return makeSuggestion(
                title: "What keeps coming back?",
                query: "What keeps coming back in my thoughts?",
                reason: "recurring pattern insight exists",
                source: .reflectionInsight
            )
        case .unfinishedLoop:
            return makeSuggestion(
                title: "Unfinished thoughts",
                query: "What unresolved thoughts have appeared recently?",
                reason: "unfinished loop insight exists",
                source: .reflectionInsight
            )
        case .gentleReminder:
            return makeSuggestion(
                title: "Saved reminders",
                query: "What reminders did I save?",
                reason: "gentle reminder insight exists",
                source: .reflectionInsight
            )
        case .connectedThread:
            return makeSuggestion(
                title: "Connected thread",
                query: "Which memories are connected by a common thread?",
                reason: "connected thread insight exists",
                source: .reflectionInsight
            )
        }
    }

    private func suggestionForTag(_ tag: String) -> RecallPromptSuggestion {
        switch tag {
        case "rest":
            return makeSuggestion(title: "Thoughts about rest", query: "Show thoughts about rest.", reason: "top tag rest", source: .tag)
        case "energy":
            return makeSuggestion(title: "Energy patterns", query: "What have I written about energy?", reason: "top tag energy", source: .tag)
        case "family":
            return makeSuggestion(title: "Family thoughts", query: "Show thoughts about family.", reason: "top tag family", source: .tag)
        case "walking":
            return makeSuggestion(title: "Walking and clarity", query: "When did walking help me feel clear?", reason: "top tag walking", source: .tag)
        case "work":
            return makeSuggestion(title: "Work reflections", query: "What have I been thinking about work?", reason: "top tag work", source: .tag)
        case "idea":
            return makeSuggestion(title: "Recent ideas", query: "What ideas have I captured recently?", reason: "top tag idea", source: .tag)
        default:
            return makeSuggestion(title: "Thoughts about \(tag)", query: "Show thoughts about \(tag).", reason: "top tag \(tag)", source: .tag)
        }
    }

    private func genericSuggestions() -> [RecallPromptSuggestion] {
        [
            makeSuggestion(title: "What keeps coming back?", query: "What keeps coming back in my thoughts?", reason: "generic fallback", source: .generic),
            makeSuggestion(title: "When did I feel clear?", query: "When did I last feel clear?", reason: "generic fallback", source: .generic),
            makeSuggestion(title: "Recent reflections", query: "What have I been reflecting on recently?", reason: "generic fallback", source: .generic),
            makeSuggestion(title: "Saved reminders", query: "What reminders did I save?", reason: "generic fallback", source: .generic),
            makeSuggestion(title: "Ideas I captured", query: "What ideas have I captured recently?", reason: "generic fallback", source: .generic)
        ]
    }

    private func makeSuggestion(
        title: String,
        query: String,
        reason: String?,
        source: RecallPromptSuggestionSource
    ) -> RecallPromptSuggestion {
        RecallPromptSuggestion(
            id: query.lowercased(),
            title: title,
            query: query,
            reason: reason,
            source: source
        )
    }

    private func dedupeSuggestions(_ suggestions: [RecallPromptSuggestion]) -> [RecallPromptSuggestion] {
        var seenTitles = Set<String>()
        var seenQueries = Set<String>()
        var output: [RecallPromptSuggestion] = []
        for suggestion in suggestions {
            let titleKey = suggestion.title.lowercased()
            let queryKey = suggestion.query.lowercased()
            guard !seenTitles.contains(titleKey), !seenQueries.contains(queryKey) else { continue }
            seenTitles.insert(titleKey)
            seenQueries.insert(queryKey)
            output.append(suggestion)
        }
        return output
    }
}
