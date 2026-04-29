import Foundation

protocol MemoryInsightRepository {
    func createInsights(_ insights: [MemoryInsight]) async throws
    func fetchRecentInsights(limit: Int) async throws -> [MemoryInsight]
    func deleteOldInsights(before date: Date) async throws
    func replaceRecentInsights(_ insights: [MemoryInsight]) async throws
}
