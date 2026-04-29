import Foundation

protocol GroundedRecallAnswerService {
    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer
}

struct GroundedRecallAnswer {
    let answer: String
    let engine: LocalIntelligenceEngine
    let usedThoughtIds: [String]
}

final class LocalGroundedRecallAnswerService: GroundedRecallAnswerService {
    private let generationService: LocalGenerationService

    init(generationService: LocalGenerationService) {
        self.generationService = generationService
    }

    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer {
        guard !memories.isEmpty else {
            return GroundedRecallAnswer(
                answer: "I couldn’t find enough related memories yet.",
                engine: .ruleBased,
                usedThoughtIds: []
            )
        }

        let topMemories = Array(memories.prefix(5))
        let usedThoughtIds = topMemories.map { $0.thought.id }

        if generationService.modelIdentifier == "template-fallback" {
            return GroundedRecallAnswer(
                answer: templateAnswer(query: query, memories: topMemories),
                engine: .ruleBased,
                usedThoughtIds: usedThoughtIds
            )
        }

        let prompt = buildPrompt(query: query, memories: topMemories)
        #if DEBUG
        print("🧠 Recall generation engine: \(generationService.modelIdentifier)")
        print("🧠 Recall retrieved memory count: \(topMemories.count)")
        print("🧠 Recall prompt characters: \(prompt.count)")
        #endif

        do {
            try await generationService.prepare()
            let generated = try await generationService.generate(
                prompt: prompt,
                maxTokens: 160,
                temperature: 0.2
            )
            let cleaned = generated.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.isEmpty { throw LocalGenerationError.emptyOutput }
            let usedFallback = (generationService as? LocalGenerationRouterService)?.didUseFallbackOnLastGenerate == true
            let engine: LocalIntelligenceEngine = usedFallback ? .templateFallback : .llamaLocal
            #if DEBUG
            print("🧠 Recall generated answer length: \(cleaned.count)")
            if usedFallback {
                print("↩️ Recall answer engine: template-fallback")
            } else {
                print("✅ Recall answer engine: llama-local")
            }
            print("🧠 Recall fallback used: \(usedFallback)")
            #endif
            return GroundedRecallAnswer(answer: cleaned, engine: engine, usedThoughtIds: usedThoughtIds)
        } catch {
            let fallback = templateAnswer(query: query, memories: topMemories)
            #if DEBUG
            print("🧠 Recall generation fallback: true error=\(error.localizedDescription)")
            print("↩️ Recall answer engine: template-fallback")
            print("🧠 Recall fallback used: true")
            #endif
            return GroundedRecallAnswer(answer: fallback, engine: .templateFallback, usedThoughtIds: usedThoughtIds)
        }
    }

    private func templateAnswer(query: String, memories: [VectorSearchResult]) -> String {
        guard let first = memories.first else {
            return "I couldn’t find enough related memories yet."
        }
        let tags = memories.flatMap { $0.thought.tags }.prefix(3).joined(separator: ", ")
        if !tags.isEmpty {
            return "A few memories point toward \(tags). This may be a theme to revisit."
        }
        let excerpt = short(first.thought.content, max: 120)
        return "The strongest related memory mentions: \"\(excerpt)\"."
    }

    private func buildPrompt(query: String, memories: [VectorSearchResult]) -> String {
        let memoryLines = memories.enumerated().map { index, result in
            let date = ThoughtDateFormatter.detailString(for: result.thought.createdAt)
            let content = short(result.thought.content, max: 240)
            let tags = result.thought.tags.prefix(3).joined(separator: ", ")
            if tags.isEmpty {
                return "\(index + 1). \(date): \(content)"
            }
            return "\(index + 1). \(date): \(content) [tags: \(tags)]"
        }.joined(separator: "\n")

        return """
        Question:
        \(query)

        Memories:
        \(memoryLines)

        Answer in one short sentence:
        """
    }

    private func short(_ text: String, max: Int) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > max else { return cleaned }
        let idx = cleaned.index(cleaned.startIndex, offsetBy: max)
        return String(cleaned[..<idx]) + "..."
    }
}
