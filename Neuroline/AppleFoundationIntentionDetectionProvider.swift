import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

final class AppleFoundationIntentionDetectionProvider: IntentionDetectionProvider {
    let providerName = "apple-foundation"

    func detectIntention(from input: IntentionDetectionInput) async throws -> IntentionDetectionResult? {
        guard isAvailable else {
            throw ReflectionProviderError.providerUnavailable("apple_intention_unavailable")
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = buildPrompt(for: input)
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            return try parseResult(from: response.content, capturedAt: input.capturedAt)
        }
        #endif

        throw ReflectionProviderError.providerUnavailable("apple_intention_unavailable")
    }

    private var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    private func buildPrompt(for input: IntentionDetectionInput) -> String {
        """
        You detect personal intentions, goals, promises, or future actions in journal memories.

        Memory:
        "\(input.memoryText.replacingOccurrences(of: "\n", with: " "))"

        Decide whether this memory expresses an intention the user wants to follow through on later.

        Examples of intentions:
        - I want to start exercising
        - I need to call my parents
        - I should sleep earlier
        - I will work on my startup idea
        - I want to stop overthinking

        Return only valid JSON:
        {
          "isIntention": true,
          "intentionText": "start exercising",
          "followUpDays": 14
        }

        Rules:
        - intentionText should be short, personal, and in the user's voice
        - followUpDays should be between 7 and 30
        - if this is not an intention, return {"isIntention": false}
        """
    }

    private func parseResult(from raw: String, capturedAt: Date) throws -> IntentionDetectionResult? {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw),
              let data = extracted.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ReflectionProviderError.malformedOutput("apple_intention_parse_failed")
        }

        let isIntention = (root["isIntention"] as? Bool) ?? false
        guard isIntention else { return nil }

        guard let intentionText = root["intentionText"] as? String,
              let sanitized = IntentionDetectionValidation.sanitize(intentionText) else {
            throw ReflectionProviderError.malformedOutput("apple_intention_text_invalid")
        }

        let followUpDays = min(30, max(7, (root["followUpDays"] as? Int) ?? IntentionFollowUpPrompt.defaultFollowUpDays))
        let followUpDate = Calendar.current.date(
            byAdding: .day,
            value: followUpDays,
            to: capturedAt
        ) ?? capturedAt.addingTimeInterval(TimeInterval(followUpDays * 86_400))

        return IntentionDetectionResult(
            intentionText: sanitized,
            suggestedFollowUpDate: followUpDate
        )
    }
}
