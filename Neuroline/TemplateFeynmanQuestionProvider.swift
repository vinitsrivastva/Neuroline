import Foundation

final class TemplateFeynmanQuestionProvider: FeynmanQuestionProvider {
    let providerName = "template-fallback"

    private let questionPool = [
        "Why do you think this mattered to you?",
        "Can you explain this feeling in simpler words?",
        "What belief is hidden inside this thought?",
        "What evidence supports this?",
        "What would you tell a friend in the same situation?"
    ]

    func generateQuestions(from input: FeynmanReflectionInput) async throws -> [FeynmanQuestion] {
        let personalized = personalize(pool: questionPool, input: input)
        return FeynmanQuestionValidation.sanitize(personalized.map { FeynmanQuestion(text: $0) })
    }

    private func personalize(pool: [String], input: FeynmanReflectionInput) -> [String] {
        let combined = (input.reflectionText + " " + input.memoryText).lowercased()
        var ordered = pool

        if combined.contains("tired") || combined.contains("rest") || combined.contains("energy") {
            ordered[1] = "What would feeling rested actually change for you?"
        }
        if combined.contains("decision") || combined.contains("choose") || combined.contains("should") {
            ordered[2] = "What are you afraid might happen if you choose differently?"
        }
        if combined.contains("family") || combined.contains("friend") || combined.contains("partner") {
            ordered[4] = "What would you want a close friend to understand about this?"
        }

        return Array(ordered.prefix(FeynmanQuestionValidation.maxCount))
    }
}
