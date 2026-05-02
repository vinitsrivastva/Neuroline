import Foundation

final class LocalGenerationRouterService: LocalGenerationService {
    private let primary: LocalGenerationService
    private let fallback: LocalGenerationService
    private var primaryPrepared = false
    private var primaryUnavailable = false
    private var usedFallbackOnLastGenerate = false

    init(primary: LocalGenerationService, fallback: LocalGenerationService) {
        self.primary = primary
        self.fallback = fallback
    }

    var modelIdentifier: String {
        if primaryPrepared { return primary.modelIdentifier }
        if primaryUnavailable { return fallback.modelIdentifier }
        return primary.modelIdentifier
    }

    var isReady: Bool {
        primaryPrepared ? primary.isReady : (primaryUnavailable ? fallback.isReady : false)
    }

    func prepare() async throws {
        #if DEBUG
        print("🧠 Attempting local generation model load")
        #endif
        if await MainActor.run(body: { RemoteConfigService.shared.config.killLocalGeneration }) {
            CrashReportingService.shared.log("local_generation_kill_remote_using_fallback_prepare")
            primaryPrepared = false
            primaryUnavailable = true
            if LocalGenerationRuntimeConfig.allowTemplateFallback {
                try await fallback.prepare()
                return
            }
            throw LocalGenerationError.modelNotReady
        }
        do {
            try await primary.prepare()
            primaryPrepared = true
            primaryUnavailable = false
            #if DEBUG
            print("✅ Local generation model ready")
            #endif
        } catch {
            primaryPrepared = false
            primaryUnavailable = true
            #if DEBUG
            print("⚠️ Local generation model unavailable, using template fallback: \(error.localizedDescription)")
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
        usedFallbackOnLastGenerate = false
        if prompt.count > LocalGenerationRuntimeConfig.maxPromptCharacters {
            throw LocalGenerationError.promptTooLong
        }

        if await MainActor.run(body: { RemoteConfigService.shared.config.killLocalGeneration }) {
            CrashReportingService.shared.log("local_generation_kill_remote_using_fallback_generate")
            usedFallbackOnLastGenerate = true
            primaryUnavailable = true
            primaryPrepared = false
            return try await fallback.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
        }

        if !primaryPrepared && !primaryUnavailable {
            try? await prepare()
        }

        if primaryPrepared {
            do {
                return try await primary.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
            } catch {
                #if DEBUG
                print("⚠️ Primary generation failed. fallback=true")
                #endif
                if LocalGenerationRuntimeConfig.allowTemplateFallback {
                    usedFallbackOnLastGenerate = true
                    primaryUnavailable = true
                    return try await fallback.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
                }
                throw error
            }
        }

        usedFallbackOnLastGenerate = true
        return try await fallback.generate(prompt: prompt, maxTokens: maxTokens, temperature: temperature)
    }

    var didUseFallbackOnLastGenerate: Bool {
        usedFallbackOnLastGenerate
    }
}
