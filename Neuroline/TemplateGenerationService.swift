import Foundation

final class TemplateGenerationService: LocalGenerationService {
    let modelIdentifier = "template-fallback"
    let isReady = true

    func prepare() async throws {}

    func generate(
        prompt: String,
        maxTokens: Int,
        temperature: Double
    ) async throws -> String {
        // This service is a stable local fallback.
        // Grounded answer construction happens in LocalGroundedRecallAnswerService.
        return "I found a few related memories around this."
    }
}
