import Foundation

final class LocalGenerationRouterService: LocalGenerationService {
    private let primary: LocalGenerationService
    private let fallback: LocalGenerationService
    private var primaryPrepared = false

    init(primary: LocalGenerationService, fallback: LocalGenerationService) {
        self.primary = primary
        self.fallback = fallback
    }

    var modelIdentifier: String {
        primaryPrepared ? primary.modelIdentifier : fallback.modelIdentifier
    }

    var isReady: Bool {
        primaryPrepared ? primary.isReady : fallback.isReady
    }

    func prepare() async throws {
        do {
            try await primary.prepare()
            primaryPrepared = true
        } catch {
            primaryPrepared = false
            #if DEBUG
            print("⚠️ Generative model missing or failed. Using template/rule fallback.")
            #endif
            if LocalGenerationRuntimeConfig.allowTemplateFallback {
                try await fallback.prepare()
            } else {
                throw error
            }
        }
    }

    func generate(
        prompt: String,
        maxTokens: Int,
        temperature: Double
    ) async throws -> String {
        if prompt.count > LocalGenerationRuntimeConfig.maxPromptCharacters {
            throw LocalGenerationError.promptTooLong
        }

        if primaryPrepared {
            do {
                return try await primary.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
            } catch {
                #if DEBUG
                print("⚠️ Primary generation failed. fallback=true")
                #endif
                if LocalGenerationRuntimeConfig.allowTemplateFallback {
                    return try await fallback.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
                }
                throw error
            }
        }

        return try await fallback.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
    }
}
