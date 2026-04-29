import Foundation

protocol QueryExpansionService {
    func expand(query: String) async throws -> QueryExpansionResult
}
