import Testing
@testable import Neuroline

struct EmbeddingMathTests {
    @Test
    func identicalVectorsHaveSimilarityOne() {
        let a: [Float] = [1, 2, 3]
        let similarity = EmbeddingMath.cosineSimilarity(a, a)
        #expect(abs(similarity - 1.0) < 0.0001)
    }

    @Test
    func orthogonalVectorsHaveSimilarityZero() {
        let a: [Float] = [1, 0]
        let b: [Float] = [0, 1]
        let similarity = EmbeddingMath.cosineSimilarity(a, b)
        #expect(abs(similarity) < 0.0001)
    }

    @Test
    func emptyVectorsReturnZero() {
        #expect(EmbeddingMath.cosineSimilarity([], []) == 0)
    }

    @Test
    func mismatchedDimensionsReturnZero() {
        let similarity = EmbeddingMath.cosineSimilarity([1, 2], [1])
        #expect(similarity == 0)
    }
}
