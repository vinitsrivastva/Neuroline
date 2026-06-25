import Foundation

protocol IntentionRepository {
    func fetchIntention(forMemoryId memoryId: String) async throws -> DetectedIntention?
    func fetchIntentions(status: IntentionStatus?) async throws -> [DetectedIntention]
    func saveIntention(_ intention: DetectedIntention) async throws
    func updateStatus(id: String, status: IntentionStatus) async throws
}
