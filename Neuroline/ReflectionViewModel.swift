import Foundation
import Combine

@MainActor
final class ReflectionViewModel: ObservableObject {
    @Published var insights: [MemoryInsight] = []
    @Published var isLoading: Bool = false
    @Published var isGenerating: Bool = false
    @Published var errorMessage: String?

    private let memoryInsightRepository: MemoryInsightRepository
    private let reflectionInsightEngine: ReflectionInsightEngine

    init(
        memoryInsightRepository: MemoryInsightRepository = AppServices.shared.memoryInsightRepository,
        reflectionInsightEngine: ReflectionInsightEngine = AppServices.shared.reflectionInsightEngine
    ) {
        self.memoryInsightRepository = memoryInsightRepository
        self.reflectionInsightEngine = reflectionInsightEngine
    }

    func loadInsights() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let existing = try await memoryInsightRepository.fetchRecentInsights(limit: 4)
            if existing.isEmpty {
                isGenerating = true
                defer { isGenerating = false }
                insights = try await reflectionInsightEngine.generateInsights(timeframeDays: 30).prefix(4).map { $0 }
            } else {
                insights = Array(existing.prefix(4))
            }
            errorMessage = nil
        } catch {
            insights = []
            errorMessage = "I couldn’t prepare reflections right now."
        }
    }

    func refreshInsights() async {
        isGenerating = true
        defer { isGenerating = false }
        do {
            insights = try await reflectionInsightEngine.generateInsights(timeframeDays: 30).prefix(4).map { $0 }
            errorMessage = nil
        } catch {
            errorMessage = "I couldn’t prepare reflections right now."
        }
    }
}
