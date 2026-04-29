import Foundation

protocol VectorSearchService {
    func searchSimilar(
        query: String,
        limit: Int,
        minimumScore: Float
    ) async throws -> [VectorSearchResult]

    func searchSimilarToThought(
        thoughtId: String,
        limit: Int,
        minimumScore: Float
    ) async throws -> [VectorSearchResult]
}
