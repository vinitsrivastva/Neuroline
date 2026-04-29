import Foundation

final class MemoryLinkingEngine {
    private let vectorSearchService: VectorSearchService
    private let memoryLinkRepository: MemoryLinkRepository
    private let strongThreshold: Float = 0.70
    private let possibleThreshold: Float = 0.62
    private let shortGenericThreshold: Float = 0.75
    private let maxLinksPerThought: Int = 3
    private let genericGreetings: Set<String> = [
        "hey", "hello", "how is it going", "hows it going", "hi"
    ]

    init(
        vectorSearchService: VectorSearchService,
        memoryLinkRepository: MemoryLinkRepository
    ) {
        self.vectorSearchService = vectorSearchService
        self.memoryLinkRepository = memoryLinkRepository
    }

    func linkSimilarMemories(for thought: Thought) async {
        do {
            let candidates = try await vectorSearchService.searchSimilarToThought(
                thoughtId: thought.id,
                limit: 8,
                minimumScore: 0.40
            )

            let topScore = candidates.first?.score ?? 0
            guard topScore >= possibleThreshold else {
                try await memoryLinkRepository.deleteLinks(for: thought.id)
                #if DEBUG
                print("🔗 Memory linking source id: \(thought.id)")
                print("🔗 Candidate score list: \(candidates.map { "\($0.thought.id.prefix(8))=\(String(format: "%.3f", $0.score))" }.joined(separator: ", "))")
                print("🔗 Links created: 0")
                print("🔗 Ignored all candidates: top score \(String(format: "%.3f", topScore)) below \(possibleThreshold)")
                #endif
                return
            }

            var ignoredReasons: [String] = []
            let filteredCandidates = candidates.filter { result in
                if result.thought.id == thought.id {
                    ignoredReasons.append("self-link blocked: \(result.thought.id)")
                    return false
                }

                let normalized = normalizeText(result.thought.content)
                if genericGreetings.contains(normalized) {
                    ignoredReasons.append("generic greeting blocked: \(result.thought.id)")
                    return false
                }

                if result.score < possibleThreshold {
                    ignoredReasons.append("score too low (\(String(format: "%.3f", result.score))): \(result.thought.id)")
                    return false
                }

                if isVeryShortGeneric(result.thought.content), result.score < shortGenericThreshold {
                    ignoredReasons.append("short/generic blocked (\(String(format: "%.3f", result.score))): \(result.thought.id)")
                    return false
                }

                return true
            }

            let links = filteredCandidates
                .prefix(maxLinksPerThought)
                .map { result in
                    MemoryLink(
                        id: UUID().uuidString,
                        sourceThoughtId: thought.id,
                        targetThoughtId: result.thought.id,
                        reason: reason(for: result.score),
                        confidence: Double(result.score),
                        createdAt: Date()
                    )
                }

            try await memoryLinkRepository.deleteLinks(for: thought.id)
            try await memoryLinkRepository.createLinks(links)

            #if DEBUG
            print("🔗 Memory linking source id: \(thought.id)")
            print("🔗 Candidate score list: \(candidates.map { "\($0.thought.id.prefix(8))=\(String(format: "%.3f", $0.score))" }.joined(separator: ", "))")
            print("🔗 Links created: \(links.count)")
            if !ignoredReasons.isEmpty {
                print("🔗 Ignored candidates: \(ignoredReasons.joined(separator: " | "))")
            }
            #endif
        } catch {
            #if DEBUG
            print("Memory linking skipped for source id=\(thought.id), error=\(error.localizedDescription)")
            #endif
        }
    }

    private func reason(for score: Float) -> String {
        switch score {
        case strongThreshold...:
            return "Strongly related memory"
        case possibleThreshold...:
            return "Similar theme"
        default:
            return "Possibly related"
        }
    }

    private func isVeryShortGeneric(_ content: String) -> Bool {
        let normalized = normalizeText(content)
        let wordCount = normalized.split(separator: " ").count
        return wordCount <= 3 || genericGreetings.contains(normalized)
    }

    private func normalizeText(_ text: String) -> String {
        text
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
