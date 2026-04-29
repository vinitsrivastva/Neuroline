import Foundation

enum LocalGenerationServiceFactory {
    static func makeGenerationService(modelExists: Bool) -> LocalGenerationService {
        _ = modelExists
        guard LocalGenerationRuntimeConfig.useLocalGenerativeModel else {
            return TemplateGenerationService()
        }
        return LocalGenerationRouterService(
            primary: LlamaCppGenerationService(),
            fallback: TemplateGenerationService()
        )
    }
}
