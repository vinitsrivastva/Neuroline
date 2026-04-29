import Foundation

final class LlamaThoughtTaggingService: ThoughtTaggingService {
    private let generationService: LocalGenerationService
    private let fallback: ThoughtTaggingService

    init(
        generationService: LocalGenerationService,
        fallback: ThoughtTaggingService = RuleBasedThoughtTaggingService()
    ) {
        self.generationService = generationService
        self.fallback = fallback
    }

    func generateTags(content: String, type: ThoughtType) async throws -> ThoughtTaggingResult {
        let prompt = """
        Generate up to 3 tags for this private personal thought.

        Return only JSON:
        {
          "tags": ["tag1", "tag2"],
          "confidence": 0.0
        }

        Rules:
        - lowercase only
        - max 3 tags
        - no hashtags
        - no spaces
        - use hyphen if needed

        Thought type:
        \(type.rawValue)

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
            return try await fallback.generateTags(content: content, type: type)
        } catch {
            return try await fallback.generateTags(content: content, type: type)
        }
    }

    private func parse(_ raw: String) -> ThoughtTaggingResult? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tagsRaw = json["tags"] as? [String] else {
            return nil
        }
        let tags = tagsRaw
            .map(TagEditingHelpers.normalizeTag)
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { acc, tag in
                if !acc.contains(tag), acc.count < 3 { acc.append(tag) }
            }
        let confidence = min(1.0, max(0.0, (json["confidence"] as? Double) ?? 0.6))
        return ThoughtTaggingResult(tags: tags, confidence: confidence, engine: .llamaLocal)
    }
}
