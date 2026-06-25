import Foundation

final class TemplateIntentionDetectionProvider: IntentionDetectionProvider {
    let providerName = "template-fallback"

    private let phrasePrefixes = [
        "i want to ",
        "i need to ",
        "i should ",
        "i will ",
        "i'm planning to ",
        "im planning to "
    ]

    func detectIntention(from input: IntentionDetectionInput) async throws -> IntentionDetectionResult? {
        let normalized = input.memoryText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return nil }

        for prefix in phrasePrefixes {
            if let extracted = extractIntention(from: input.memoryText, normalized: normalized, prefix: prefix),
               let sanitized = IntentionDetectionValidation.sanitize(extracted) {
                return IntentionDetectionResult(
                    intentionText: sanitized,
                    suggestedFollowUpDate: suggestedFollowUpDate(for: input)
                )
            }
        }
        return nil
    }

    private func extractIntention(from original: String, normalized: String, prefix: String) -> String? {
        guard let range = normalized.range(of: prefix) else { return nil }

        let start = original.index(original.startIndex, offsetBy: normalized.distance(from: normalized.startIndex, to: range.upperBound))
        let remainder = String(original[start...])
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let stopCharacters = CharacterSet(charactersIn: ".!?\n")
        let clause = remainder.components(separatedBy: stopCharacters).first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return clause
    }

    private func suggestedFollowUpDate(for input: IntentionDetectionInput) -> Date {
        if let scheduled = ThoughtScheduleFormatter.parseScheduledDate(from: input.memoryText, reference: input.capturedAt) {
            return scheduled
        }
        return Calendar.current.date(
            byAdding: .day,
            value: IntentionFollowUpPrompt.defaultFollowUpDays,
            to: input.capturedAt
        ) ?? input.capturedAt.addingTimeInterval(TimeInterval(IntentionFollowUpPrompt.defaultFollowUpDays * 86_400))
    }
}
