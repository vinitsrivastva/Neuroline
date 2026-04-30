import Foundation

final class LlamaCppGenerationService: LocalGenerationService {
    let modelIdentifier = LlamaGenerationModelConfig.modelIdentifier
    private let queue = DispatchQueue(label: "Neuroline.LlamaGeneration", qos: .userInitiated)
    private let bridge = LlamaCppGenerationBridge()
    private let pipeline = LocalAIPipeline.shared
    private var isPrepared = false
    #if DEBUG
    private var hasRunSmokeTest = false
    #endif
    var isReady: Bool { queue.sync { isPrepared } }

    func prepare() async throws {
        if isReady { return }
        let lookup = resolveModelLookup()
        #if DEBUG
        print("📦 Expected generation GGUF file: \(LlamaGenerationModelConfig.fileName).\(LlamaGenerationModelConfig.fileExtension)")
        print("📦 Bundle lookup root result: \(lookup.rootURL?.path ?? "nil")")
        print("📦 Bundle lookup Models/ result: \(lookup.modelsURL?.path ?? "nil")")
        print("📦 Bundle lookup Models filename-only result: \(lookup.modelsFilenameOnlyURL?.path ?? "nil")")
        #endif
        guard let modelURL = lookup.finalURL else {
            #if DEBUG
            print("⚠️ Local generation model missing. Add Models/\(LlamaGenerationModelConfig.fileName).\(LlamaGenerationModelConfig.fileExtension) to Xcode, enable Target Membership, and verify Build Phases -> Copy Bundle Resources.")
            #endif
            throw LocalGenerationError.modelMissing
        }

        #if DEBUG
        print("✅ Bundle lookup succeeded for local generation model.")
        print("📦 Generation model path found: \(modelURL.path)")
        if let attributes = try? FileManager.default.attributesOfItem(atPath: modelURL.path),
           let bytes = attributes[.size] as? NSNumber {
            print("📦 Generation GGUF file size: \(bytes.int64Value) bytes")
        }
        if let headerData = try? Data(contentsOf: modelURL, options: [.mappedIfSafe]),
           headerData.count >= 4,
           let header = String(data: headerData.prefix(4), encoding: .ascii) {
            print("📦 Generation GGUF header: \(header)")
        } else {
            print("📦 Generation GGUF header: unavailable")
        }
        #endif

        let loaded = try await pipeline.runGeneration {
            #if DEBUG
            print("🧠 Attempting local generation model load")
            print("🧠 Bridge init started")
            #endif
            let success = self.queue.sync {
                self.bridge.initModel(withPath: modelURL.path)
            }
            #if DEBUG
            if success {
                print("🧠 Bridge init success")
            } else {
                print("🧠 Bridge init failed: \(self.bridge.lastFailureReason())")
            }
            #endif
            return success
        }

        guard loaded else {
            throw LocalGenerationError.modelLoadFailed
        }
        queue.sync { isPrepared = true }
        #if DEBUG
        print("✅ Local generation model ready")
        if !hasRunSmokeTest {
            hasRunSmokeTest = true
            Task.detached(priority: .utility) { [weak self] in
                await self?.testGenerationSmoke()
            }
        }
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
        let output: String? = try await pipeline.runGeneration {
            self.queue.sync {
                self.bridge.generate(withPrompt: cleanedPrompt, maxTokens: maxTokens, temperature: temperature)
            }
        }
        guard let output else {
            throw LocalGenerationError.generationFailed
        }
        let cleaned = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            throw LocalGenerationError.emptyOutput
        }
        return cleaned
    }

    private func resolveModelLookup() -> (rootURL: URL?, modelsURL: URL?, modelsFilenameOnlyURL: URL?, finalURL: URL?) {
        let rootURL = Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension
        )
        let modelsURL = Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension,
            subdirectory: "Models"
        )
        let modelsFilenameOnlyURL = Bundle.main.url(
            forResource: "\(LlamaGenerationModelConfig.fileName).\(LlamaGenerationModelConfig.fileExtension)",
            withExtension: nil,
            subdirectory: "Models"
        )
        let final = rootURL ?? modelsURL ?? modelsFilenameOnlyURL
        return (rootURL, modelsURL, modelsFilenameOnlyURL, final)
    }

    #if DEBUG
    private func testGenerationSmoke() async {
        do {
            guard isReady else { return }
            let output = try await generate(prompt: "Say OK", maxTokens: 24, temperature: 0.1)
            print("🧪 Generation smoke test output length: \(output.count)")
            print("🧪 Generation smoke test passed: \(output.lowercased().contains("ok"))")
        } catch {
            print("🧪 Generation smoke test failed: \(error.localizedDescription)")
        }
    }
    #endif
}
