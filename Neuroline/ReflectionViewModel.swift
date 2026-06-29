import Foundation
import Combine

@MainActor
final class ReflectionViewModel: ObservableObject {
    @Published var insights: [MemoryInsight] = []
    /// Premium “memory is taking shape” card — not a completed `MemoryInsight`, not counted in reflection dedupe.
    @Published var pendingMemoryBuild: ReflectionPendingMemoryDisplay?
    @Published var isLoading: Bool = false
    @Published var isGenerating: Bool = false
    @Published var errorMessage: String?
    @Published var hasEnoughData: Bool = true
    @Published private(set) var totalCapturedThoughtCount: Int = 0
    /// `nil` for Pro (no counter). Free tier: refreshes remaining today.
    @Published private(set) var reflectionRefreshRemainingToday: Int? = nil

    @Published var feynmanQuestionsByInsightId: [String: [FeynmanQuestion]] = [:]
    @Published var feynmanAnswersByInsightId: [String: [FeynmanAnswerRecord]] = [:]
    @Published var feynmanAnswerTextsByInsightId: [String: [String: String]] = [:]
    @Published var feynmanLoadingInsightIds: Set<String> = []
    @Published var feynmanErrorByInsightId: [String: String] = [:]

    private let memoryInsightRepository: MemoryInsightRepository
    private let reflectionInsightEngine: ReflectionInsightEngine
    private let thoughtRepository: ThoughtRepository
    private let feynmanReflectionService: FeynmanReflectionService
    private let maxInsightCacheAge: TimeInterval = 12 * 60 * 60
    private let insightGenerationTimeoutNanoseconds: UInt64 = 20_000_000_000

    init(
        memoryInsightRepository: MemoryInsightRepository = AppServices.shared.memoryInsightRepository,
        reflectionInsightEngine: ReflectionInsightEngine = AppServices.shared.reflectionInsightEngine,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        feynmanReflectionService: FeynmanReflectionService = AppServices.shared.feynmanReflectionService
    ) {
        self.memoryInsightRepository = memoryInsightRepository
        self.reflectionInsightEngine = reflectionInsightEngine
        self.thoughtRepository = thoughtRepository
        self.feynmanReflectionService = feynmanReflectionService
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
            totalCapturedThoughtCount = try await thoughtRepository.countThoughts()
            let recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: 50)
            hasEnoughData = recentThoughts.count >= 3
            guard hasEnoughData else {
                insights = []
                pendingMemoryBuild = nil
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
                let outcome = try await generateInsightsWithTimeout(mode: .normal)
                insights = Array(outcome.insights.prefix(4))
                pendingMemoryBuild = outcome.pendingMemoryBuild
                #if DEBUG
                print("🪞 Generated insights count: \(outcome.insights.count)")
                print("[Reflection] completedCardCount=\(insights.count)")
                print("[Reflection] visiblePendingCardCount=\(pendingMemoryBuild != nil ? 1 : 0)")
                #endif
            } else {
                insights = Array(existing.prefix(4))
                pendingMemoryBuild = nil
            }
            #if DEBUG
            print("🪞 Rendering dynamic insights count: \(insights.count)")
            #endif
            errorMessage = nil
            syncReflectionRefreshQuota()
            prefetchFeynmanQuestions()
        } catch {
            insights = []
            pendingMemoryBuild = nil
            errorMessage = "I couldn’t prepare reflections right now."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "reflection", "stage": "load"])
            syncReflectionRefreshQuota()
        }
    }

    func refreshInsights() async {
        if isGenerating { return }

        let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        guard ReflectionDailyRefreshLimiter.canRefresh(isPro: isPro) else {
            syncReflectionRefreshQuota()
            return
        }

        #if DEBUG
        print("[Reflection] Reflection refresh started")
        print("🪞 Reflection refreshInsights started")
        #endif
        isGenerating = true
        defer { isGenerating = false }
        do {
            totalCapturedThoughtCount = try await thoughtRepository.countThoughts()
            let recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: 50)
            hasEnoughData = recentThoughts.count >= 3
            guard hasEnoughData else {
                insights = []
                pendingMemoryBuild = nil
                errorMessage = nil
                syncReflectionRefreshQuota()
                #if DEBUG
                print("🪞 Reflection refresh skipped. not enough thoughts=\(recentThoughts.count)")
                #endif
                return
            }

            #if DEBUG
            let debugForce = UserDefaults.standard.bool(forKey: "neuroline.reflection.forceRegenerate")
            let mode: ReflectionRefreshMode = debugForce ? .forceRegenerate : .normal
            #else
            let mode: ReflectionRefreshMode = .normal
            #endif
            let outcome = try await generateInsightsWithTimeout(mode: mode)
            insights = Array(outcome.insights.prefix(4))
            pendingMemoryBuild = outcome.pendingMemoryBuild
            #if DEBUG
            print("🪞 Generated insights count: \(outcome.insights.count)")
            print("🪞 Rendering dynamic insights count: \(insights.count)")
            print("[Reflection] completedCardCount=\(insights.count)")
            print("[Reflection] visiblePendingCardCount=\(pendingMemoryBuild != nil ? 1 : 0)")
            #endif
            errorMessage = nil
            ReflectionDailyRefreshLimiter.recordSuccessfulRefresh(isPro: isPro)
            syncReflectionRefreshQuota()
            prefetchFeynmanQuestions()
        } catch {
            errorMessage = userMessage(for: error)
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "reflection", "stage": "refresh"])
            syncReflectionRefreshQuota()
        }
    }

    func syncReflectionRefreshQuota() {
        let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        reflectionRefreshRemainingToday = ReflectionDailyRefreshLimiter.remaining(isPro: isPro)
    }

    func loadFeynmanQuestions(for insight: MemoryInsight) async {
        let insightId = insight.id
        if feynmanLoadingInsightIds.contains(insightId) { return }
        if feynmanQuestionsByInsightId[insightId] != nil { return }

        feynmanLoadingInsightIds.insert(insightId)
        feynmanErrorByInsightId[insightId] = nil
        defer { feynmanLoadingInsightIds.remove(insightId) }

        do {
            async let questionsTask = feynmanReflectionService.loadQuestions(for: insight)
            async let answersTask = feynmanReflectionService.loadAnswers(for: insightId)
            async let answerTextsTask = feynmanReflectionService.answerTexts(for: insightId)
            let questions = try await questionsTask
            let answers = try await answersTask
            let answerTexts = try await answerTextsTask
            feynmanQuestionsByInsightId[insightId] = questions
            feynmanAnswersByInsightId[insightId] = answers
            feynmanAnswerTextsByInsightId[insightId] = answerTexts
        } catch {
            feynmanErrorByInsightId[insightId] = "Couldn't load guided reflection."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "guided-reflection", "stage": "load"])
        }
    }

    func saveFeynmanAnswer(
        insight: MemoryInsight,
        question: FeynmanQuestion,
        answerText: String
    ) async -> Bool {
        do {
            _ = try await feynmanReflectionService.saveAnswer(
                insight: insight,
                question: question,
                answerText: answerText
            )
            async let answersTask = feynmanReflectionService.loadAnswers(for: insight.id)
            async let answerTextsTask = feynmanReflectionService.answerTexts(for: insight.id)
            feynmanAnswersByInsightId[insight.id] = try await answersTask
            feynmanAnswerTextsByInsightId[insight.id] = try await answerTextsTask
            NotificationCenter.default.post(
                name: .thoughtsDidChange,
                object: nil,
                userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
            )
            return true
        } catch {
            feynmanErrorByInsightId[insight.id] = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save your answer."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "guided-reflection", "stage": "save"])
            return false
        }
    }

    func feynmanAnswer(for insightId: String, questionText: String) -> FeynmanAnswerRecord? {
        feynmanAnswersByInsightId[insightId]?.first { $0.questionText == questionText }
    }

    func feynmanAnswerText(for insightId: String, questionText: String) -> String? {
        feynmanAnswerTextsByInsightId[insightId]?[questionText]
    }

    private func prefetchFeynmanQuestions() {
        for insight in insights {
            Task { await loadFeynmanQuestions(for: insight) }
        }
    }

    private func insightsAreStale(_ insights: [MemoryInsight]) -> Bool {
        guard let latestInsightDate = insights.map(\.createdAt).max() else { return true }
        return Date().timeIntervalSince(latestInsightDate) > maxInsightCacheAge
    }

    private func generateInsightsWithTimeout(mode: ReflectionRefreshMode) async throws -> ReflectionInsightsGenerationOutcome {
        let reflectionEngine = reflectionInsightEngine
        let timeout = insightGenerationTimeoutNanoseconds
        return try await withThrowingTaskGroup(of: ReflectionInsightsGenerationOutcome.self) { group in
            group.addTask {
                try await reflectionEngine.generateInsights(timeframeDays: 30, refreshMode: mode)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: timeout)
                throw ReflectionRefreshError.timeout
            }

            let first = try await group.next() ?? ReflectionInsightsGenerationOutcome(insights: [], pendingMemoryBuild: nil)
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
