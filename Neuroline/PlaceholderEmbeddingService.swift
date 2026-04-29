import Foundation

actor PlaceholderEmbeddingService: LocalEmbeddingService {
    let modelIdentifier = "placeholder-hash-embedding-v1"
    let dimensions = 128

    private var ready = false

    func prepare() async throws {
        guard dimensions > 0 else {
            throw LocalEmbeddingError.invalidDimensions
        }
        ready = true
    }

    func embed(text: String) async throws -> [Float] {
        guard ready else {
            throw LocalEmbeddingError.modelNotReady
        }

        let normalized = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else {
            throw LocalEmbeddingError.emptyInput
        }

        var vector = Array(repeating: Float(0), count: dimensions)
        let tokens = normalized.split { !$0.isLetter && !$0.isNumber }
        let safeTokens = tokens.isEmpty ? [Substring(normalized)] : tokens

        for (tokenIndex, token) in safeTokens.enumerated() {
            let tokenText = String(token)
            let hash = fnv1a64(tokenText)

            let primaryIndex = Int(hash % UInt64(dimensions))
            let secondaryIndex = Int((hash >> 32) % UInt64(dimensions))
            let weight = 1.0 / Float(max(tokenText.count, 1))
            let positionBoost = 1.0 / Float(tokenIndex + 1)

            vector[primaryIndex] += weight * positionBoost
            vector[secondaryIndex] += (weight * 0.5) * positionBoost
        }

        let norm = sqrt(vector.reduce(0) { $0 + ($1 * $1) })
        guard norm > 0 else {
            throw LocalEmbeddingError.embeddingFailed
        }

        return vector.map { $0 / norm }
    }

    // Development-only deterministic placeholder.
    // Not a semantic model; replace with a real local model (llama.cpp/ONNX) later.
    private func fnv1a64(_ value: String) -> UInt64 {
        let offsetBasis: UInt64 = 1469598103934665603
        let prime: UInt64 = 1099511628211
        var hash = offsetBasis
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return hash
    }
}
