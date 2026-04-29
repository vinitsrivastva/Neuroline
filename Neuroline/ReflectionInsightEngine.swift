import Foundation

final class ReflectionInsightEngine {
    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let memoryInsightRepository: MemoryInsightRepository
    private let summaryService: ReflectionSummaryService

    init(
        thoughtRepository: ThoughtRepository,
        memoryLinkRepository: MemoryLinkRepository,
        memoryInsightRepository: MemoryInsightRepository,
        summaryService: ReflectionSummaryService
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.memoryInsightRepository = memoryInsightRepository
        self.summaryService = summaryService
    }

    func generateInsights(timeframeDays: Int = 30) async throws -> [MemoryInsight] {
        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -timeframeDays, to: end) ?? end.addingTimeInterval(-30 * 24 * 3600)
        let thoughts = try await thoughtRepository.fetchThoughts(from: start, to: end)

        #if DEBUG
        print("🪞 Reflection thoughts analyzed: \(thoughts.count)")
        #endif

        guard thoughts.count >= 3 else { return [] }

        var insights: [MemoryInsight] = []
        let thoughtIndex = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0) })

        let ignoredTags: Set<String> = ["thought", "note", "misc", "random"]
        let allTags = thoughts.flatMap(\.tags).map { $0.lowercased() }.filter { !ignoredTags.contains($0) }
        let tagCounts = Dictionary(allTags.map { ($0, 1) }, uniquingKeysWith: +)
        #if DEBUG
        print("🪞 Reflection top tags: \(tagCounts.sorted { $0.value > $1.value }.prefix(5))")
        #endif

        if let topTag = tagCounts.max(by: { $0.value < $1.value }) {
            let topTags = tagCounts.sorted { $0.value > $1.value }.prefix(3).map(\.key)
            let themeTitle = topTags.joined(separator: " and ").capitalized
            let evidence = thoughts
                .filter { thought in thought.tags.contains { topTags.contains($0.lowercased()) } }
                .prefix(5)
                .map(\.id)
            let themeConfidence: Double = topTag.value >= 3 ? 0.75 : (topTag.value == 2 ? 0.65 : 0.50)
            insights.append(
                try await makeRefinedInsight(
                    type: .topTheme,
                    draftTitle: themeTitle.isEmpty ? "Top theme" : themeTitle,
                    draftSummary: "You have been returning to thoughts around \(topTags.joined(separator: ", ")).",
                    evidenceThoughtIds: evidence,
                    confidence: themeConfidence,
                    thoughtIndex: thoughtIndex
                )
            )
        }

        let stopWords: Set<String> = [
            "the","and","is","to","i","a","of","for","in","it","this","that","have","been","am","are","was","were","my","me","with","on","at","from","as","by","or","but","so","just","really","very","want","need"
        ]
        let meaningfulWords: Set<String> = [
            "rest","tired","break","pause","energy","walk","clarity","clear","family","work","idea","build","decision","sleep","stress","disconnect","slow","focus","mom","job"
        ]
        let wordsByThought: [(String, Set<String>)] = thoughts.map { thought in
            let tokens = thought.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            let filtered = Set(tokens.filter { token in
                if meaningfulWords.contains(token) { return true }
                return token.count >= 4 && !stopWords.contains(token)
            })
            return (thought.id, filtered)
        }
        var wordToThoughtIds: [String: Set<String>] = [:]
        for (thoughtId, words) in wordsByThought {
            for word in words {
                wordToThoughtIds[word, default: []].insert(thoughtId)
            }
        }
        let repeatedMeaningful = wordToThoughtIds
            .filter { meaningfulWords.contains($0.key) && $0.value.count >= 2 }
            .sorted { $0.value.count > $1.value.count }
        #if DEBUG
        print("🪞 Reflection repeated words: \(repeatedMeaningful.prefix(5).map { "\($0.key)=\($0.value.count)" })")
        #endif

        if let recurring = repeatedMeaningful.first {
            let word = recurring.key
            let evidence = Array(recurring.value.prefix(5))
            let title: String
            let summary: String
            switch word {
            case "rest", "break", "pause", "tired", "slow":
                title = "A recurring need to pause"
                summary = "Several recent thoughts point toward rest, space, or slowing down."
            case "walk", "clarity", "clear":
                title = "Clarity after movement"
                summary = "Your recent reflections often connect walking with feeling clearer."
            case "family", "mom":
                title = "Family is on your mind"
                summary = "Family-related reminders and thoughts have appeared more than once recently."
            default:
                title = "Recurring pattern"
                summary = "Several recent thoughts point toward a pattern that may be worth revisiting."
            }
            insights.append(
                try await makeRefinedInsight(
                    type: .recurringPattern,
                    draftTitle: title,
                    draftSummary: summary,
                    evidenceThoughtIds: evidence,
                    confidence: recurring.value.count >= 3 ? 0.70 : 0.60,
                    thoughtIndex: thoughtIndex
                )
            )
        }

        var loopEvidence: [String] = []
        for thought in thoughts.prefix(12) {
            let links = try await memoryLinkRepository.fetchLinks(for: thought.id)
            if links.count >= 2 {
                loopEvidence.append(thought.id)
            }
            if loopEvidence.count >= 5 { break }
        }
        if !loopEvidence.isEmpty {
            let loopThoughts = loopEvidence.compactMap { thoughtIndex[$0] }
            let joinedTags = loopThoughts.flatMap(\.tags).map { $0.lowercased() }
            let topLoopTag = Dictionary(joinedTags.map { ($0, 1) }, uniquingKeysWith: +).max(by: { $0.value < $1.value })?.key
            let loopTitle = topLoopTag == "rest" ? "Taking a break keeps returning" : "Something keeps coming back"
            let loopSummary = topLoopTag == "rest"
                ? "The idea of stepping back or resting has appeared across multiple thoughts."
                : "One theme has appeared across multiple memories recently. This may be worth revisiting."
            insights.append(
                try await makeRefinedInsight(
                    type: .unfinishedLoop,
                    draftTitle: loopTitle,
                    draftSummary: loopSummary,
                    evidenceThoughtIds: loopEvidence,
                    confidence: 0.65,
                    thoughtIndex: thoughtIndex
                )
            )
        } else if let fallback = repeatedMeaningful.first, fallback.value.count >= 2 {
            insights.append(
                try await makeRefinedInsight(
                    type: .unfinishedLoop,
                    draftTitle: "Something keeps coming back",
                    draftSummary: "A pattern has appeared across multiple thoughts recently. This may be worth revisiting.",
                    evidenceThoughtIds: Array(fallback.value.prefix(5)),
                    confidence: 0.55,
                    thoughtIndex: thoughtIndex
                )
            )
        }

        let reminders = thoughts.filter { $0.type == .reminder || $0.tags.contains(where: { $0.lowercased() == "reminder" }) }
        if let reminder = reminders.first {
            let reminderSnippet = reminder.content.split(separator: ".").first.map(String.init) ?? "a recent reminder"
            let concise = reminderSnippet.prefix(60)
            insights.append(
                try await makeRefinedInsight(
                    type: .gentleReminder,
                    draftTitle: "A small reminder",
                    draftSummary: "You saved a reminder that may still matter: \(concise).",
                    evidenceThoughtIds: [reminder.id],
                    confidence: 0.60,
                    thoughtIndex: thoughtIndex
                )
            )
        }

        if insights.isEmpty {
            let evidence = thoughts.prefix(3).map(\.id)
            insights.append(
                try await makeRefinedInsight(
                    type: .recurringPattern,
                    draftTitle: "A few early signals",
                    draftSummary: "Your recent thoughts are starting to form a private memory trail.",
                    evidenceThoughtIds: evidence,
                    confidence: 0.40,
                    thoughtIndex: thoughtIndex
                )
            )
        }

        insights = Array(insights.prefix(4))
        try await memoryInsightRepository.replaceRecentInsights(insights)
        try await memoryInsightRepository.deleteOldInsights(before: Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date.distantPast)

        #if DEBUG
        print("🪞 Reflection insights generated: \(insights.count)")
        print("🪞 Reflection insight types: \(insights.map(\.insightType.rawValue))")
        #endif

        return insights
    }

    private func makeRefinedInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughtIds: [String],
        confidence: Double,
        thoughtIndex: [String: Thought]
    ) async throws -> MemoryInsight {
        let evidenceThoughts = evidenceThoughtIds.compactMap { thoughtIndex[$0] }
        let refined = try await summaryService.refineInsight(
            type: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            evidenceThoughts: evidenceThoughts
        )

        #if DEBUG
        print("🪞 Reflection summary engine: \(refined.engine.rawValue)")
        #endif

        return MemoryInsight(
            id: UUID().uuidString,
            insightType: type,
            title: refined.title,
            summary: refined.summary,
            evidenceThoughtIds: evidenceThoughtIds,
            confidence: confidence,
            createdAt: Date()
        )
    }
}
