import Foundation

enum EmbeddingMath {
    static func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }

        var dot: Float = 0
        var normA: Float = 0
        var normB: Float = 0

        for i in 0..<a.count {
            dot += a[i] * b[i]
            normA += a[i] * a[i]
            normB += b[i] * b[i]
        }

        let denom = sqrt(normA) * sqrt(normB)
        guard denom > 0 else { return 0 }
        let raw = dot / denom
        return min(1, max(-1, raw))
    }

    static func normalize(_ vector: [Float]) -> [Float] {
        guard !vector.isEmpty else { return [] }
        let norm = sqrt(vector.reduce(Float(0)) { $0 + ($1 * $1) })
        guard norm > 0 else { return Array(repeating: 0, count: vector.count) }
        return vector.map { $0 / norm }
    }
}

// Backward-compatible helper used in existing tests.
func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Float {
    EmbeddingMath.cosineSimilarity(a, b)
}
