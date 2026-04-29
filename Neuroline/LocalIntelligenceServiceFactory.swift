import Foundation

final class LocalIntelligenceServiceFactory {
    static func makeClassificationService(generationService: LocalGenerationService) -> ThoughtClassificationService {
        if LocalGenerationRuntimeConfig.useLocalGenerativeModel {
            return LlamaThoughtClassificationService(generationService: generationService)
        }
        return RuleBasedThoughtClassificationService()
    }

    static func makeTaggingService(generationService: LocalGenerationService) -> ThoughtTaggingService {
        if LocalGenerationRuntimeConfig.useLocalGenerativeModel {
            return LlamaThoughtTaggingService(generationService: generationService)
        }
        return RuleBasedThoughtTaggingService()
    }

    static func makeReflectionSummaryService(generationService: LocalGenerationService) -> ReflectionSummaryService {
        if LocalGenerationRuntimeConfig.useLocalGenerativeModel {
            return LlamaReflectionSummaryService(generationService: generationService)
        }
        return RuleBasedReflectionSummaryService()
    }
}
