import Foundation

enum LocalGenerationServiceFactory {
    static func makeGenerationService(modelExists: Bool) -> LocalGenerationService {
        guard LocalGenerationRuntimeConfig.useLocalGenerativeModel else {
            return TemplateGenerationService()
        }
        if modelExists {
            return LocalGenerationRouterService(
                primary: LlamaCppGenerationService(),
                fallback: TemplateGenerationService()
            )
        }
        #if DEBUG
        print("⚠️ Generative model missing. Using template/rule-based fallback.")
        #endif
        return TemplateGenerationService()
    }
}
