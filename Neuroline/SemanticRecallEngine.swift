import Foundation

enum RecallMatchQuality {
    case strong
    case possible
    case none
}

struct SemanticRecallResult {
    let query: String
    let answer: String
    let answerEngine: LocalIntelligenceEngine
    let memories: [VectorSearchResult]
    let possibleMemories: [VectorSearchResult]
    let matchQuality: RecallMatchQuality
}

protocol SemanticRecallEngineProtocol {
    func recall(query: String, limit: Int) async throws -> SemanticRecallResult
}

final class SemanticRecallEngine: SemanticRecallEngineProtocol {
    private let vectorSearchService: VectorSearchService
    private let groundedAnswerService: GroundedRecallAnswerService
    private let queryExpansionService: QueryExpansionService

    init(
        vectorSearchService: VectorSearchService,
        groundedAnswerService: GroundedRecallAnswerService,
        queryExpansionService: QueryExpansionService
    ) {
        self.vectorSearchService = vectorSearchService
        self.groundedAnswerService = groundedAnswerService
        self.queryExpansionService = queryExpansionService
    }

    func recall(query: String, limit: Int = 5) async throws -> SemanticRecallResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return SemanticRecallResult(
                query: "",
                answer: "I couldn’t find enough related memories yet.",
                answerEngine: .ruleBased,
                memories: [],
                possibleMemories: [],
                matchQuality: .none
            )
        }

        let expansion: QueryExpansionResult
        do {
            expansion = try await queryExpansionService.expand(query: trimmed)
        } catch {
            expansion = QueryExpansionResult(
                originalQuery: trimmed,
                expandedQuery: trimmed,
                relatedTerms: [],
                engine: .ruleBased
            )
        }
        #if DEBUG
        print("🧠 Recall query original: \(expansion.originalQuery)")
        print("🧠 Recall query expanded: \(expansion.expandedQuery)")
        print("🧠 Recall query expansion engine: \(expansion.engine.rawValue)")
        print("🧠 Recall related terms: \(expansion.relatedTerms.joined(separator: ", "))")
        #endif

        let strongInitial = try await vectorSearchService.searchSimilar(
            query: expansion.expandedQuery,
            limit: limit,
            minimumScore: 0.60
        )
        var possibleCandidates: [VectorSearchResult] = []
        if strongInitial.count < 2 {
            let relaxed = try await vectorSearchService.searchSimilar(query: expansion.expandedQuery, limit: max(limit, 8), minimumScore: 0.50)
            possibleCandidates = relaxed.filter { $0.score < 0.60 }
        }

        let strongResults = strongInitial
            .filter { !isLowValueRecallCandidate($0.thought, score: $0.score) }
            .prefix(3)
        let possibleResults = possibleCandidates
            .filter { !isLowValueRecallCandidate($0.thought, score: $0.score) }
            .prefix(3)

        #if DEBUG
        let allScores = (strongInitial + possibleCandidates).prefix(5).map { String(format: "%.2f", $0.score) }.joined(separator: ", ")
        print("🔎 Recall query: \(trimmed)")
        print("📊 Recall top scores: [\(allScores)]")
        print("✅ Recall filtered strong=\(strongResults.count) possible=\(possibleResults.count)")
        #endif

        if !strongResults.isEmpty {
            let grounded: GroundedRecallAnswer
            do {
                grounded = try await groundedAnswerService.generateAnswer(
                    query: expansion.originalQuery,
                    memories: Array(strongResults)
                )
            } catch {
                #if DEBUG
                print("🧠 Recall grounded answer fallback due to error: \(error.localizedDescription)")
                #endif
                grounded = GroundedRecallAnswer(
                    answer: "I found a few related memories around this.",
                    engine: .ruleBased,
                    usedThoughtIds: Array(strongResults).map { $0.thought.id }
                )
            }
            return SemanticRecallResult(
                query: expansion.originalQuery,
                answer: grounded.answer,
                answerEngine: grounded.engine,
                memories: Array(strongResults),
                possibleMemories: [],
                matchQuality: .strong
            )
        }

        if !possibleResults.isEmpty {
            return SemanticRecallResult(
                query: expansion.originalQuery,
                answer: "I found a few possible matches, but nothing strongly related yet.",
                answerEngine: .ruleBased,
                memories: [],
                possibleMemories: Array(possibleResults),
                matchQuality: .possible
            )
        }

        return SemanticRecallResult(
            query: expansion.originalQuery,
            answer: "I couldn’t find enough related memories yet.",
            answerEngine: .ruleBased,
            memories: [],
            possibleMemories: [],
            matchQuality: .none
        )
    }

    private func excerpt(_ text: String, limit: Int = 120) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > limit else { return cleaned }
        let end = cleaned.index(cleaned.startIndex, offsetBy: limit)
        return String(cleaned[..<end]) + "..."
    }

    private func relativeDate(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 120 { return "just now" }
        if interval < 3600 { return "a few minutes ago" }
        if Calendar.current.isDateInToday(date) { return "earlier today" }
        if Calendar.current.isDateInYesterday(date) { return "yesterday" }
        if interval < 7 * 24 * 3600 { return "last week" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }

    private func isLowValueRecallCandidate(_ thought: Thought, score: Float) -> Bool {
        let text = thought.content.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let words = text.split { !$0.isLetter && !$0.isNumber }
        if words.count < 4, score < 0.70 { return true }
        let greetings = ["hey", "hello", "how is it going", "how's it going", "hi"]
        if greetings.contains(where: { text.contains($0) }), score < 0.75 { return true }
        return false
    }
}
