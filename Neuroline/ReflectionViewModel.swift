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
    private let maxInsightCacheAge: TimeInterval = 12 * 60 * 60
    private let insightGenerationTimeoutNanoseconds: UInt64 = 20_000_000_000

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
        if isLoading { return }
        #if DEBUG
        print("[Reflection] Reflection load started (cache or generate)")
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
            if existing.isEmpty || insightsAreStale(existing) {
                isGenerating = true
                defer { isGenerating = false }
                let generated = try await generateInsightsWithTimeout()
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
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "reflection", "stage": "load"])
        }
    }

    func refreshInsights() async {
        if isGenerating { return }

        let rc = RemoteConfigService.shared.config
        if reflectionQuotaEnforced,
           ReflectionWeeklyRefreshLimiter.remaining(limit: rc.freeReflectionPerWeek) <= 0 {
            errorMessage = "You’ve reached your reflection refreshes for this week."
            CrashReportingService.shared.log("reflection_refresh_blocked_week_quota")
            return
        }

        #if DEBUG
        print("[Reflection] Reflection refresh started")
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

            let generated = try await generateInsightsWithTimeout()
            insights = Array(generated.prefix(4))
            #if DEBUG
            print("🪞 Generated insights count: \(generated.count)")
            print("🪞 Rendering dynamic insights count: \(insights.count)")
            #endif
            errorMessage = nil

            let limits = RemoteConfigService.shared.config
            if reflectionQuotaEnforced {
                ReflectionWeeklyRefreshLimiter.recordSuccessfulRefresh(limit: limits.freeReflectionPerWeek)
            }
        } catch {
            errorMessage = userMessage(for: error)
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "reflection", "stage": "refresh"])
        }
    }

    /// Free-tier weekly refresh cap (explicit refresh only — initial load unaffected).
    private var reflectionQuotaEnforced: Bool {
        let pro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        let cfg = RemoteConfigService.shared.config
        return PlanLimitsProvider.shouldEnforceFreeStarterLimits(isPro: pro, config: cfg)
            && cfg.freeReflectionPerWeek > 0
    }

    private func insightsAreStale(_ insights: [MemoryInsight]) -> Bool {
        guard let latestInsightDate = insights.map(\.createdAt).max() else { return true }
        return Date().timeIntervalSince(latestInsightDate) > maxInsightCacheAge
    }

    private func generateInsightsWithTimeout() async throws -> [MemoryInsight] {
        let reflectionEngine = reflectionInsightEngine
        let timeout = insightGenerationTimeoutNanoseconds
        return try await withThrowingTaskGroup(of: [MemoryInsight].self) { group in
            group.addTask {
                try await reflectionEngine.generateInsights(timeframeDays: 30)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: timeout)
                throw ReflectionRefreshError.timeout
            }

            let first = try await group.next() ?? []
            group.cancelAll()
            return first
        }
    }

    private func userMessage(for error: Error) -> String {
        if let refreshError = error as? ReflectionRefreshError, refreshError == .timeout {
            return "Reflection is taking too long. Please try again."
        }
        return "I couldn’t prepare reflections right now."
    }
}

private enum ReflectionRefreshError: Error {
    case timeout
}
