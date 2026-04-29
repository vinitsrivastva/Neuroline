import Foundation
import Testing
@testable import Neuroline

struct PlaceholderEmbeddingServiceTests {
    @Test
    func sameInputReturnsSameVector() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        let first = try await service.embed(text: "I feel calm after a walk")
        let second = try await service.embed(text: "I feel calm after a walk")

        #expect(first == second)
    }

    @Test
    func vectorHasExpectedDimensions() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        let vector = try await service.embed(text: "remember to call mom")
        #expect(vector.count == 128)
    }

    @Test
    func vectorIsUnitNormalized() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        let vector = try await service.embed(text: "energy and rest are linked for me")
        let norm = sqrt(vector.reduce(Float(0)) { $0 + ($1 * $1) })
        #expect(abs(norm - 1.0) < 0.0001)
    }

    @Test
    func emptyInputThrows() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        do {
            _ = try await service.embed(text: "   ")
            Issue.record("Expected empty input to throw")
        } catch let error as LocalEmbeddingError {
            #expect(error == .emptyInput)
        }
    }

    @Test
    func differentTextProducesDifferentVectors() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        let a = try await service.embed(text: "I should call mom this weekend")
        let b = try await service.embed(text: "I feel clear after a morning walk")

        #expect(a != b)
    }

    @Test
    func cosineSimilarityBehavesAsExpected() async throws {
        let service = PlaceholderEmbeddingService()
        try await service.prepare()

        let sameA = try await service.embed(text: "I need more rest")
        let sameB = try await service.embed(text: "I need more rest")
        let other = try await service.embed(text: "remember to buy groceries")

        let identicalSimilarity = cosineSimilarity(sameA, sameB)
        let unrelatedSimilarity = cosineSimilarity(sameA, other)

        #expect(identicalSimilarity > 0.99)
        #expect(unrelatedSimilarity < identicalSimilarity)
    }
}
