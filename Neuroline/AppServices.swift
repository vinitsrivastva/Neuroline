import Foundation

final class AppServices {
    static let shared = AppServices()

    let database: LocalDatabase
    let thoughtRepository: ThoughtRepository
    let localEmbeddingService: LocalEmbeddingService
    let thoughtEmbeddingRepository: ThoughtEmbeddingRepository
    let memoryLinkRepository: MemoryLinkRepository
    let memoryInsightRepository: MemoryInsightRepository
    let thoughtClassificationService: ThoughtClassificationService
    let thoughtTaggingService: ThoughtTaggingService
    let reflectionSummaryService: ReflectionSummaryService
    let thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    let vectorSearchService: VectorSearchService
    let memoryLinkingEngine: MemoryLinkingEngine
    let memoryLinkBackfillService: MemoryLinkBackfillService
    let reflectionInsightEngine: ReflectionInsightEngine
    let semanticRecallEngine: SemanticRecallEngineProtocol
    let recallPromptSuggestionService: RecallPromptSuggestionService
    let localGenerationService: LocalGenerationService
    let groundedRecallAnswerService: GroundedRecallAnswerService
    let queryExpansionService: QueryExpansionService
    let noteImportParser: NoteImportParser
    let importService: ImportService
    let embeddingBackfillService: EmbeddingBackfillServiceProtocol
    let feynmanReflectionService: FeynmanReflectionService
    let intentionDetectionService: IntentionDetectionService
    let enhancedAIModelManager: EnhancedAIModelManager
    let reminderNotificationService: ReminderNotificationService
    let thoughtRemindMeService: ThoughtRemindMeService
    #if DEBUG
    let embeddingDebugService: EmbeddingDebugService
    #endif

    private init() {
        do {
            let database = try LocalDatabase()
            self.database = database
            self.thoughtRepository = SQLiteThoughtRepository(dbQueue: database.dbQueue)
            if EmbeddingRuntimeConfig.useLlamaCppEmbeddings {
                #if DEBUG
                let expectedFileName = "\(LlamaEmbeddingModelConfig.fileName).\(LlamaEmbeddingModelConfig.fileExtension)"
                let modelExists =
                    Bundle.main.url(
                        forResource: LlamaEmbeddingModelConfig.fileName,
                        withExtension: LlamaEmbeddingModelConfig.fileExtension
                    ) != nil ||
                    Bundle.main.url(
                        forResource: LlamaEmbeddingModelConfig.fileName,
                        withExtension: LlamaEmbeddingModelConfig.fileExtension,
                        subdirectory: "Models"
                    ) != nil ||
                    Bundle.main.url(
                        forResource: expectedFileName,
                        withExtension: nil,
                        subdirectory: "Models"
                    ) != nil
                if modelExists || !EmbeddingRuntimeConfig.allowPlaceholderFallbackInDebug {
                    self.localEmbeddingService = LlamaCppEmbeddingService()
                } else {
                    self.localEmbeddingService = PlaceholderEmbeddingService()
                    print("⚠️ \(expectedFileName) missing from app bundle. Using placeholder embeddings in DEBUG.")
                }
                #else
                self.localEmbeddingService = LlamaCppEmbeddingService()
                #endif
            } else {
                self.localEmbeddingService = PlaceholderEmbeddingService()
            }
            self.thoughtEmbeddingRepository = SQLiteThoughtEmbeddingRepository(dbQueue: database.dbQueue)
            self.memoryLinkRepository = SQLiteMemoryLinkRepository(dbQueue: database.dbQueue)
            self.memoryInsightRepository = SQLiteMemoryInsightRepository(dbQueue: database.dbQueue)
            self.vectorSearchService = LocalVectorSearchService(
                embeddingService: localEmbeddingService,
                embeddingRepository: thoughtEmbeddingRepository,
                thoughtRepository: thoughtRepository
            )
            self.memoryLinkingEngine = MemoryLinkingEngine(
                vectorSearchService: vectorSearchService,
                memoryLinkRepository: memoryLinkRepository
            )
            let generationModelExists = Bundle.main.url(
                forResource: LlamaGenerationModelConfig.fileName,
                withExtension: LlamaGenerationModelConfig.fileExtension,
                subdirectory: "Models"
            ) != nil || Bundle.main.url(
                forResource: LlamaGenerationModelConfig.fileName,
                withExtension: LlamaGenerationModelConfig.fileExtension
            ) != nil
            self.localGenerationService = LocalGenerationServiceFactory.makeGenerationService(modelExists: generationModelExists)
            self.thoughtClassificationService = LocalIntelligenceServiceFactory.makeClassificationService(generationService: localGenerationService)
            self.thoughtTaggingService = LocalIntelligenceServiceFactory.makeTaggingService(generationService: localGenerationService)
            self.reflectionSummaryService = LocalIntelligenceServiceFactory.makeReflectionSummaryService(generationService: localGenerationService)
            self.groundedRecallAnswerService = LocalGroundedRecallAnswerService(
                generationService: localGenerationService
            )
            if LocalGenerationRuntimeConfig.useLocalGenerativeModel {
                self.queryExpansionService = LlamaQueryExpansionService(generationService: localGenerationService)
            } else {
                self.queryExpansionService = RuleBasedQueryExpansionService()
            }
            self.thoughtEnrichmentEngine = ThoughtEnrichmentEngine(
                embeddingService: localEmbeddingService,
                embeddingRepository: thoughtEmbeddingRepository,
                memoryLinkingEngine: memoryLinkingEngine,
                thoughtRepository: thoughtRepository,
                classificationService: thoughtClassificationService,
                taggingService: thoughtTaggingService
            )
            self.semanticRecallEngine = SemanticRecallEngine(
                vectorSearchService: vectorSearchService,
                groundedAnswerService: groundedRecallAnswerService,
                queryExpansionService: queryExpansionService,
                telemetry: RecallPipelineTelemetryContext(
                    embeddingService: localEmbeddingService,
                    embeddingRepository: thoughtEmbeddingRepository
                )
            )
            self.recallPromptSuggestionService = LocalRecallPromptSuggestionService(
                thoughtRepository: thoughtRepository,
                memoryInsightRepository: memoryInsightRepository,
                memoryLinkRepository: memoryLinkRepository
            )
            self.noteImportParser = LocalNoteImportParser()
            self.importService = LocalImportService(
                parser: noteImportParser,
                thoughtRepository: thoughtRepository,
                thoughtClassificationService: thoughtClassificationService,
                thoughtTaggingService: thoughtTaggingService,
                thoughtEnrichmentEngine: thoughtEnrichmentEngine
            )
            self.reflectionInsightEngine = ReflectionInsightEngine(
                thoughtRepository: thoughtRepository,
                thoughtEmbeddingRepository: thoughtEmbeddingRepository,
                memoryLinkRepository: memoryLinkRepository,
                memoryInsightRepository: memoryInsightRepository,
                summaryService: reflectionSummaryService
            )
            self.embeddingBackfillService = EmbeddingBackfillService(
                thoughtRepository: thoughtRepository,
                embeddingRepository: thoughtEmbeddingRepository,
                embeddingService: localEmbeddingService
            )
            self.memoryLinkBackfillService = MemoryLinkBackfillService(
                thoughtRepository: thoughtRepository,
                memoryLinkRepository: memoryLinkRepository,
                memoryLinkingEngine: memoryLinkingEngine
            )
            let feynmanRepository = SQLiteFeynmanReflectionRepository(dbQueue: database.dbQueue)
            self.feynmanReflectionService = FeynmanReflectionService(
                thoughtRepository: thoughtRepository,
                memoryLinkRepository: memoryLinkRepository,
                feynmanRepository: feynmanRepository,
                thoughtEnrichmentEngine: thoughtEnrichmentEngine
            )
            let intentionRepository = SQLiteIntentionRepository(dbQueue: database.dbQueue)
            self.intentionDetectionService = IntentionDetectionService(
                thoughtRepository: thoughtRepository,
                memoryLinkRepository: memoryLinkRepository,
                intentionRepository: intentionRepository,
                thoughtEnrichmentEngine: thoughtEnrichmentEngine
            )
            thoughtEnrichmentEngine.attachIntentionDetectionService(self.intentionDetectionService)
            self.enhancedAIModelManager = EnhancedAIModelManager.shared
            self.reminderNotificationService = ReminderNotificationService()
            let reminderRepository = SQLiteThoughtReminderRepository(dbQueue: database.dbQueue)
            self.thoughtRemindMeService = ThoughtRemindMeService(
                thoughtRepository: thoughtRepository,
                reminderRepository: reminderRepository,
                notificationService: reminderNotificationService,
                widgetService: WidgetThoughtService()
            )
            Task.detached(priority: .utility) { [thoughtRemindMeService] in
                await thoughtRemindMeService.reconcileOnLaunch()
            }
            Task.detached(priority: .utility) { [thoughtRepository] in
                await Self.rebuildKeyboardIndex(thoughtRepository: thoughtRepository)
            }
            Task.detached(priority: .utility) { [embeddingBackfillService, thoughtRepository, thoughtEnrichmentEngine] in
                await embeddingBackfillService.backfillMissingEmbeddings(limit: 25)
                let pending = (try? await thoughtRepository.fetchThoughtIdsPendingMemoryWork(limit: 20)) ?? []
                for id in pending {
                    thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: id)
                }
            }
            Task.detached(priority: .utility) { [memoryLinkBackfillService] in
                await memoryLinkBackfillService.backfillLinks(limit: 25)
            }
            #if DEBUG
            let runOneTimeDebugEmbeddingAndLinkRebuildOnLaunch = false
            if runOneTimeDebugEmbeddingAndLinkRebuildOnLaunch {
                Task.detached(priority: .utility) { [embeddingBackfillService, memoryLinkBackfillService] in
                    await embeddingBackfillService.debugBackfillAndRebuildExistingThoughts(
                        memoryLinkBackfillService: memoryLinkBackfillService,
                        thoughtScanLimit: 2_000
                    )
                }
            }
            let runDebugMemoryLinkRebuildOnLaunch = false
            if runDebugMemoryLinkRebuildOnLaunch {
                Task.detached(priority: .utility) { [memoryLinkBackfillService] in
                    await memoryLinkBackfillService.debugRebuildAllLinks(limit: 300)
                }
            }
            #endif
            #if DEBUG
            print("🧠 Embedding runtime:", localEmbeddingService.modelIdentifier)
            print("📦 Embedding model identifier:", localEmbeddingService.modelIdentifier)
            let reflectionConfig = ReflectionGenerationConfig.current
            let shouldPreloadSmol = reflectionConfig.provider == .smolLM2 &&
                reflectionConfig.enableSmolLM2Provider &&
                generationModelExists
            if shouldPreloadSmol {
                Task.detached(priority: .utility) { [localGenerationService] in
                    do {
                        try await localGenerationService.prepare()
                        print("🧠 Generation runtime:", localGenerationService.modelIdentifier)
                    } catch {
                        print("🧠 Generation runtime:", localGenerationService.modelIdentifier)
                    }
                }
            } else {
                print("[ReflectionModel:SmolLM2] skipped=true reason=provider_not_selected")
            }
            if localEmbeddingService.dimensions > 0 {
                print("📐 Embedding dimensions:", localEmbeddingService.dimensions)
            } else {
                print("📐 Embedding dimensions pending first embedding generation.")
            }
            self.embeddingDebugService = EmbeddingDebugService(dbQueue: database.dbQueue)
            #endif
        } catch {
            fatalError("Failed to initialize local SQLite database: \(error)")
        }
    }

    private static func rebuildKeyboardIndex(thoughtRepository: ThoughtRepository) async {
        let captures = KeyboardIndexManager.shared.consumeCaptures()
        for capture in captures {
            _ = try? await thoughtRepository.createThought(
                content: capture.text, source: .text, type: .thought,
                tags: [], summary: nil, voiceNote: nil, attachment: nil
            )
        }

        guard let thoughts = try? await thoughtRepository.fetchRecentThoughts(limit: 500) else { return }
        let tuples = thoughts.map { t in
            (id: t.id, content: t.content, summary: t.summary,
             type: t.type.rawValue, source: t.source.rawValue,
             tags: t.tags, createdAt: t.createdAt, updatedAt: t.updatedAt)
        }
        KeyboardIndexManager.shared.fullRebuild(thoughts: tuples)
    }
}
