import Foundation

struct IntentionDetectionInput: Equatable {
    let memoryText: String
    let capturedAt: Date
}

struct IntentionDetectionResult: Equatable {
    let intentionText: String
    let suggestedFollowUpDate: Date
}

protocol IntentionDetectionProvider {
    var providerName: String { get }
    func detectIntention(from input: IntentionDetectionInput) async throws -> IntentionDetectionResult?
}

enum IntentionDetectionValidation {
    static let minTextLength = 4
    static let maxTextLength = 280

    static func sanitize(_ text: String) -> String? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
        guard cleaned.count >= minTextLength, cleaned.count <= maxTextLength else { return nil }
        return cleaned
    }
}
