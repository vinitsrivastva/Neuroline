import Foundation

protocol LocalGenerationService {
    var modelIdentifier: String { get }
    var isReady: Bool { get }
    func prepare() async throws
    func generate(
        prompt: String,
        maxTokens: Int,
        temperature: Double
    ) async throws -> String
}

enum LocalGenerationError: Error {
    case modelMissing
    case modelLoadFailed
    case modelNotReady
    case generationFailed
    case emptyOutput
    case promptTooLong
}

extension LocalGenerationError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .modelMissing:
            return "Local generative model file is missing."
        case .modelLoadFailed:
            return "Could not load local generative model."
        case .modelNotReady:
            return "Local generative model is not ready."
        case .generationFailed:
            return "Local generation failed."
        case .emptyOutput:
            return "Generation returned empty output."
        case .promptTooLong:
            return "Prompt is too long for local generation."
        }
    }
}
