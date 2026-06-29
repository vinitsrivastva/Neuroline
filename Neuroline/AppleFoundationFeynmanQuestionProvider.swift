import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

final class AppleFoundationFeynmanQuestionProvider: FeynmanQuestionProvider {
    let providerName = "apple-foundation"

    func generateQuestions(from input: FeynmanReflectionInput) async throws -> [FeynmanQuestion] {
        guard isAvailable else {
            throw ReflectionProviderError.providerUnavailable("apple_guided_reflection_unavailable")
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = buildPrompt(for: input)
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            guard let questions = try parseQuestions(from: response.content),
                  FeynmanQuestionValidation.isValid(questions) else {
                throw ReflectionProviderError.malformedOutput("apple_guided_reflection_parse_failed")
            }
            return FeynmanQuestionValidation.sanitize(questions)
        }
        #endif

        throw ReflectionProviderError.providerUnavailable("apple_guided_reflection_unavailable")
    }

    private var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    private func buildPrompt(for input: FeynmanReflectionInput) -> String {
        let related = input.relatedMemoryTexts.prefix(3).enumerated().map { index, text in
            "\(index + 1). \"\(text.replacingOccurrences(of: "\n", with: " "))\""
        }.joined(separator: "\n")

        let relatedBlock = related.isEmpty ? "None provided." : related
        let categoryGuide = GuidedReflectionCategory.allCases.map { category in
            "- \(category.rawValue): \(category.defaultQuestion)"
        }.joined(separator: "\n")

        return """
        You guide someone through a short guided reflection on their own memory.

        Original memory:
        "\(input.memoryText.replacingOccurrences(of: "\n", with: " "))"

        Reflection about this memory:
        "\(input.reflectionText.replacingOccurrences(of: "\n", with: " "))"

        Related memories:
        \(relatedBlock)

        Write exactly one personalized question for each category:
        \(categoryGuide)

        Rules:
        - simple, direct, and personal (use "you")
        - tailored to this specific memory and reflection
        - not clinical, academic, or repetitive
        - each question should feel like a natural next step in understanding

        Return only valid JSON:
        {
          "questions": [
            { "category": "clarify", "text": "..." },
            { "category": "emotion", "text": "..." },
            { "category": "assumption", "text": "..." },
            { "category": "reframe", "text": "..." },
            { "category": "action", "text": "..." }
          ]
        }
        """
    }

    private func parseQuestions(from raw: String) throws -> [FeynmanQuestion]? {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw),
              let data = extracted.data(using: .utf8) else {
            return nil
        }

        if let dto = try? JSONDecoder().decode(GuidedReflectionQuestionsDTO.self, from: data) {
            return dto.questions.compactMap { item in
                guard let category = GuidedReflectionCategory(rawValue: item.category.lowercased()),
                      let text = FeynmanQuestionValidation.sanitizeText(item.text) else {
                    return nil
                }
                return FeynmanQuestion(text: text, category: category)
            }
        }

        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let items = root["questions"] as? [[String: Any]] {
            return items.compactMap { item in
                guard let categoryRaw = item["category"] as? String,
                      let category = GuidedReflectionCategory(rawValue: categoryRaw.lowercased()),
                      let text = item["text"] as? String,
                      let sanitized = FeynmanQuestionValidation.sanitizeText(text) else {
                    return nil
                }
                return FeynmanQuestion(text: sanitized, category: category)
            }
        }

        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let items = root["questions"] as? [String] {
            return zip(GuidedReflectionCategory.allCases, items).map { category, text in
                FeynmanQuestion(text: text, category: category)
            }
        }

        return nil
    }
}

private struct GuidedReflectionQuestionsDTO: Decodable {
    struct Item: Decodable {
        let category: String
        let text: String
    }

    let questions: [Item]
}
