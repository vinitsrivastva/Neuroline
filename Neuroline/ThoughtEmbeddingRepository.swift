import Foundation

enum ThoughtEmbeddingRepositoryError: LocalizedError {
    case malformedEmbeddingData
    case dimensionsMismatch

    var errorDescription: String? {
        switch self {
        case .malformedEmbeddingData:
            return "Stored embedding data is malformed."
        case .dimensionsMismatch:
            return "Stored embedding dimensions do not match."
        }
    }
}

protocol ThoughtEmbeddingRepository {
    func upsertEmbedding(_ embedding: ThoughtEmbedding) async throws
    func fetchEmbedding(thoughtId: String) async throws -> ThoughtEmbedding?
    func fetchAllEmbeddings(model: String?) async throws -> [ThoughtEmbedding]
    func fetchEmbeddings(thoughtIds: [String], model: String?) async throws -> [ThoughtEmbedding]
    func deleteEmbedding(thoughtId: String) async throws
}
