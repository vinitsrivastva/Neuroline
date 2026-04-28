import Combine
import Foundation

@MainActor
final class MemoryTimelineViewModel: ObservableObject {
    @Published var recentThoughts: [Thought] = []

    private let thoughtRepository: ThoughtRepository

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        self.thoughtRepository = thoughtRepository
    }

    func loadRecentThoughts(limit: Int = 20) {
        Task {
            do {
                recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: limit)
            } catch {
                recentThoughts = []
            }
        }
    }
}
