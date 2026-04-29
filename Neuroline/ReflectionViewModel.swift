import Foundation
import Combine

@MainActor
final class ReflectionViewModel: ObservableObject {
    @Published var insights: [MemoryInsight] = []
    @Published var isLoading: Bool = false
    @Published var isGenerating: Bool = false
    @Published var errorMessage: String?
    @Published var hasEnoughData: Bool = true

    private let memoryInsightRepository: MemoryInsightRepository
    private let reflectionInsightEngine: ReflectionInsightEngine
    private let thoughtRepository: ThoughtRepository

    init(
        memoryInsightRepository: MemoryInsightRepository = AppServices.shared.memoryInsightRepository,
        reflectionInsightEngine: ReflectionInsightEngine = AppServices.shared.reflectionInsightEngine,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository
    ) {
        self.memoryInsightRepository = memoryInsightRepository
        self.reflectionInsightEngine = reflectionInsightEngine
        self.thoughtRepository = thoughtRepository
    }

    func loadInsights() async {
        #if DEBUG
        print("🪞 Reflection loadInsights started")
        #endif
        isLoading = true
        defer { isLoading = false }
        do {
            let recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: 50)
            hasEnoughData = recentThoughts.count >= 3
            guard hasEnoughData else {
                insights = []
                errorMessage = nil
                #if DEBUG
                print("🪞 Reflection not enough data. thoughts=\(recentThoughts.count)")
                #endif
                return
            }

            let existing = try await memoryInsightRepository.fetchRecentInsights(limit: 4)
            #if DEBUG
            print("🪞 Existing insights count: \(existing.count)")
            #endif
            if existing.isEmpty {
                isGenerating = true
                defer { isGenerating = false }
                let generated = try await reflectionInsightEngine.generateInsights(timeframeDays: 30)
                insights = Array(generated.prefix(4))
                #if DEBUG
                print("🪞 Generated insights count: \(generated.count)")
                #endif
            } else {
                insights = Array(existing.prefix(4))
            }
            #if DEBUG
            print("🪞 Rendering dynamic insights count: \(insights.count)")
            #endif
            errorMessage = nil
        } catch {
            insights = []
            errorMessage = "I couldn’t prepare reflections right now."
        }
    }

    func refreshInsights() async {
        #if DEBUG
        print("🪞 Reflection refreshInsights started")
        #endif
        isGenerating = true
        defer { isGenerating = false }
        do {
            let recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: 50)
            hasEnoughData = recentThoughts.count >= 3
            guard hasEnoughData else {
                insights = []
                errorMessage = nil
                #if DEBUG
                print("🪞 Reflection refresh skipped. not enough thoughts=\(recentThoughts.count)")
                #endif
                return
            }

            let generated = try await reflectionInsightEngine.generateInsights(timeframeDays: 30)
            insights = Array(generated.prefix(4))
            #if DEBUG
            print("🪞 Generated insights count: \(generated.count)")
            print("🪞 Rendering dynamic insights count: \(insights.count)")
            #endif
            errorMessage = nil
        } catch {
            errorMessage = "I couldn’t prepare reflections right now."
        }
    }
}
