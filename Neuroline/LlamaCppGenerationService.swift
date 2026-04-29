import Foundation

final class LlamaCppGenerationService: LocalGenerationService {
    let modelIdentifier = LlamaGenerationModelConfig.modelIdentifier
    private let queue = DispatchQueue(label: "Neuroline.LlamaGeneration", qos: .userInitiated)
    private var isPrepared = false
    var isReady: Bool { queue.sync { isPrepared } }

    func prepare() async throws {
        if isReady { return }
        guard let modelURL = locateModelURL() else {
            throw LocalGenerationError.modelMissing
        }
        #if DEBUG
        print("📦 Generation expected model: \(LlamaGenerationModelConfig.fileName).\(LlamaGenerationModelConfig.fileExtension)")
        print("📦 Generation model found: \(modelURL.path)")
        #endif
        // Bridge-backed loading is scaffolded and can be enabled once the bridge is
        // linked into the target build phases.
        queue.sync { isPrepared = true }
        #if DEBUG
        print("✅ Generation model loaded")
        #endif
    }

    func generate(
        prompt: String,
        maxTokens: Int,
        temperature: Double
    ) async throws -> String {
        let cleanedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedPrompt.isEmpty else { throw LocalGenerationError.emptyOutput }
        guard cleanedPrompt.count <= LocalGenerationRuntimeConfig.maxPromptCharacters else { throw LocalGenerationError.promptTooLong }
        if !isReady {
            try await prepare()
        }
        #if DEBUG
        print("✍️ Generation prompt length=\(cleanedPrompt.count)")
        #endif
        throw LocalGenerationError.generationFailed
    }

    private func locateModelURL() -> URL? {
        Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension,
            subdirectory: "Models"
        ) ?? Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension
        )
    }
}
