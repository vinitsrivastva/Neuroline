import Combine
import Foundation

@MainActor
final class SemanticRecallViewModel: ObservableObject {
    @Published var query: String = ""
    @Published var answer: String?
    @Published var results: [VectorSearchResult] = []
    @Published var possibleResults: [VectorSearchResult] = []
    @Published var matchQuality: RecallMatchQuality = .none
    @Published var isSearching: Bool = false
    @Published var errorMessage: String?
    @Published var statusMessage: String?
    @Published var suggestions: [RecallPromptSuggestion] = []

    private let semanticRecallEngine: SemanticRecallEngineProtocol
    private let embeddingBackfillService: EmbeddingBackfillServiceProtocol
    private let recallPromptSuggestionService: RecallPromptSuggestionService
    private let thoughtRepository: ThoughtRepository

    init(
        semanticRecallEngine: SemanticRecallEngineProtocol = AppServices.shared.semanticRecallEngine,
        embeddingBackfillService: EmbeddingBackfillServiceProtocol = AppServices.shared.embeddingBackfillService,
        recallPromptSuggestionService: RecallPromptSuggestionService = AppServices.shared.recallPromptSuggestionService,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository
    ) {
        self.semanticRecallEngine = semanticRecallEngine
        self.embeddingBackfillService = embeddingBackfillService
        self.recallPromptSuggestionService = recallPromptSuggestionService
        self.thoughtRepository = thoughtRepository
    }

    func ask() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSearching = true
        errorMessage = nil
        statusMessage = "Preparing memory recall…"
        defer { isSearching = false }

        do {
            let missing = try await embeddingBackfillService.countMissingEmbeddingsForCurrentModel()
            if missing > 0 {
                statusMessage = "Your memories are still being prepared for recall."
                await embeddingBackfillService.backfillMissingEmbeddings(limit: 10)
            }
            let engine = semanticRecallEngine
            let recall = try await Task.detached(priority: .userInitiated) {
                try await engine.recall(query: trimmed, limit: 5)
            }.value
            answer = recall.answer
            results = recall.memories
            possibleResults = recall.possibleMemories
            matchQuality = recall.matchQuality
            statusMessage = nil
            if results.isEmpty && possibleResults.isEmpty {
                let stillMissing = try await embeddingBackfillService.countMissingEmbeddingsForCurrentModel()
                if stillMissing > 0 {
                    answer = "Your memories are still being prepared for recall."
                }
            }
        } catch LocalEmbeddingError.modelMissing {
            CrashReportingService.shared.recordNonFatalMessage("embedding_model_missing", context: ["feature": "recall"])
            errorMessage = "Memory recall is unavailable."
            await runKeywordFallback(query: trimmed)
            statusMessage = nil
        } catch LocalEmbeddingError.modelLoadFailed {
            CrashReportingService.shared.recordNonFatalMessage("embedding_model_load_failed", context: ["feature": "recall"])
            errorMessage = "Memory recall is unavailable."
            await runKeywordFallback(query: trimmed)
            statusMessage = nil
        } catch {
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "recall", "stage": "ask"])
            errorMessage = "I couldn’t search your saved memories. Please try again."
            statusMessage = nil
        }
    }

    func clear() {
        query = ""
        answer = nil
        results = []
        possibleResults = []
        matchQuality = .none
        errorMessage = nil
        statusMessage = nil
    }

    func loadSuggestions() async {
        do {
            suggestions = try await recallPromptSuggestionService.generateSuggestions(limit: 4)
        } catch {
            suggestions = genericFallbackSuggestions()
        }
    }

    func selectSuggestion(_ suggestion: RecallPromptSuggestion) async {
        query = suggestion.query
        await ask()
    }

    private func genericFallbackSuggestions() -> [RecallPromptSuggestion] {
        [
            RecallPromptSuggestion(id: "what-keeps-coming-back", title: "What keeps coming back?", query: "What keeps coming back in my thoughts?", reason: "fallback", source: .generic),
            RecallPromptSuggestion(id: "when-did-i-feel-clear", title: "When did I feel clear?", query: "When did I last feel clear?", reason: "fallback", source: .generic),
            RecallPromptSuggestion(id: "recent-reflections", title: "Recent reflections", query: "What have I been reflecting on recently?", reason: "fallback", source: .generic),
            RecallPromptSuggestion(id: "saved-reminders", title: "Saved reminders", query: "What reminders did I save?", reason: "fallback", source: .generic)
        ]
    }

    private func runKeywordFallback(query: String) async {
        do {
            let thoughts = try await thoughtRepository.searchThoughts(query: query, limit: 5)
            let mapped = thoughts.map {
                VectorSearchResult(
                    thought: $0,
                    score: 0.0
                )
            }
            results = []
            possibleResults = mapped
            matchQuality = mapped.isEmpty ? .none : .possible
            if answer == nil {
                answer = mapped.isEmpty ? "I couldn’t find enough related memories yet." : "I found a few keyword matches while memory recall is unavailable."
            }
        } catch {
            // Keep original user-safe error message.
        }
    }
}
