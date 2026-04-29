import Foundation

final class LlamaThoughtClassificationService: ThoughtClassificationService {
    private let generationService: LocalGenerationService
    private let fallback: ThoughtClassificationService

    init(
        generationService: LocalGenerationService,
        fallback: ThoughtClassificationService = RuleBasedThoughtClassificationService()
    ) {
        self.generationService = generationService
        self.fallback = fallback
    }

    func classify(content: String) async throws -> ThoughtClassificationResult {
        let prompt = """
        Classify this private personal thought into one type:
        thought, reflection, reminder, idea, decision, intention.

        Return only JSON:
        {
          "type": "...",
          "confidence": 0.0,
          "reason": "short reason"
        }

        Thought:
        \(content)
        """

        do {
            try await generationService.prepare()
            let response = try await generationService.generate(
                prompt: prompt,
                maxTokens: 80,
                temperature: 0.1
            )
            if let parsed = parse(response) {
                return parsed
            }
            return try await fallback.classify(content: content)
        } catch {
            return try await fallback.classify(content: content)
        }
    }

    private func parse(_ raw: String) -> ThoughtClassificationResult? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let typeString = json["type"] as? String,
              let type = ThoughtType(rawValue: typeString.lowercased()) else {
            return nil
        }
        let confidence = min(1.0, max(0.0, (json["confidence"] as? Double) ?? 0.6))
        let reason = json["reason"] as? String
        return ThoughtClassificationResult(type: type, confidence: confidence, reason: reason, engine: .llamaLocal)
    }
}
