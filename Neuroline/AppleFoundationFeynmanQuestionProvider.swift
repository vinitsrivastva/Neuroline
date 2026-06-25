import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

final class AppleFoundationFeynmanQuestionProvider: FeynmanQuestionProvider {
    let providerName = "apple-foundation"

    func generateQuestions(from input: FeynmanReflectionInput) async throws -> [FeynmanQuestion] {
        guard isAvailable else {
            throw ReflectionProviderError.providerUnavailable("apple_feynman_unavailable")
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = buildPrompt(for: input)
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            guard let questions = try parseQuestions(from: response.content),
                  FeynmanQuestionValidation.isValid(questions) else {
                throw ReflectionProviderError.malformedOutput("apple_feynman_parse_failed")
            }
            return FeynmanQuestionValidation.sanitize(questions)
        }
        #endif

        throw ReflectionProviderError.providerUnavailable("apple_feynman_unavailable")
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

        let relatedBlock = related.isEmpty
            ? "None provided."
            : related

        return """
        You help someone understand their own memories more deeply using Feynman-style questions.

        Original memory:
        "\(input.memoryText.replacingOccurrences(of: "\n", with: " "))"

        Reflection about this memory:
        "\(input.reflectionText.replacingOccurrences(of: "\n", with: " "))"

        Related memories:
        \(relatedBlock)

        Write 3 to 5 follow-up questions that are:
        - simple and direct
        - personal (use "you")
        - focused on understanding feelings, beliefs, and meaning
        - not clinical or academic
        - not repeating the reflection verbatim

        Good examples:
        - Why do you think this mattered to you?
        - Can you explain this feeling in simpler words?
        - What belief is hidden inside this thought?
        - What evidence supports this?
        - What would you tell a friend in the same situation?

        Return only valid JSON:
        {
          "questions": [
            "question one",
            "question two"
          ]
        }
        """
    }

    private func parseQuestions(from raw: String) throws -> [FeynmanQuestion]? {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw),
              let data = extracted.data(using: .utf8) else {
            return nil
        }

        if let dto = try? JSONDecoder().decode(FeynmanQuestionsDTO.self, from: data) {
            return dto.questions.map { FeynmanQuestion(text: $0) }
        }

        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let items = root["questions"] as? [String] {
            return items.map { FeynmanQuestion(text: $0) }
        }

        return nil
    }
}

private struct FeynmanQuestionsDTO: Decodable {
    let questions: [String]
}
