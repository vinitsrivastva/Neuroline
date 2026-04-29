import Foundation

enum LocalEmbeddingError: LocalizedError, Equatable {
    case emptyInput
    case modelMissing
    case modelLoadFailed
    case modelNotReady
    case embeddingFailed
    case invalidDimensions

    var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "Cannot generate a local embedding for empty text."
        case .modelMissing:
            return "Local memory model is missing."
        case .modelLoadFailed:
            return "Local memory model could not be loaded."
        case .modelNotReady:
            return "Local embedding model is not ready."
        case .embeddingFailed:
            return "Local embedding generation failed."
        case .invalidDimensions:
            return "Local embedding dimensions are invalid."
        }
    }
}

protocol LocalEmbeddingService {
    var modelIdentifier: String { get }
    var dimensions: Int { get }
    func prepare() async throws
    func embed(text: String) async throws -> [Float]
}
