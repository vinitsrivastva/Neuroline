import Foundation

enum LocalGenerationServiceFactory {
    static func makeGenerationService(modelExists: Bool) -> LocalGenerationService {
        guard LocalGenerationRuntimeConfig.useLocalGenerativeModel else {
            return TemplateGenerationService()
        }
        guard modelExists else {
            return TemplateGenerationService()
        }
        return LocalGenerationRouterService(
            primary: LlamaCppGenerationService(),
            fallback: TemplateGenerationService()
        )
    }
}
