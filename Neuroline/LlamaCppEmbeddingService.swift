import Foundation

final class LlamaCppEmbeddingService: LocalEmbeddingService {
    let modelIdentifier = LlamaEmbeddingModelConfig.modelIdentifier
    private(set) var dimensions: Int = 0

    private let bridge = LlamaCppEmbeddingBridge()
    private let bridgeQueue = DispatchQueue(label: "com.neuroline.llama.embedding.bridge")
    private let pipeline = LocalAIPipeline.shared
    private let lock = NSLock()
    private var ready = false

    func prepare() async throws {
        lock.lock()
        let alreadyReady = ready
        lock.unlock()
        if alreadyReady { return }

        let expectedFileName = "\(LlamaEmbeddingModelConfig.fileName).\(LlamaEmbeddingModelConfig.fileExtension)"
        let modelURL =
            Bundle.main.url(
                forResource: LlamaEmbeddingModelConfig.fileName,
                withExtension: LlamaEmbeddingModelConfig.fileExtension
            ) ??
            Bundle.main.url(
                forResource: LlamaEmbeddingModelConfig.fileName,
                withExtension: LlamaEmbeddingModelConfig.fileExtension,
                subdirectory: "Models"
            ) ??
            Bundle.main.url(
                forResource: expectedFileName,
                withExtension: nil,
                subdirectory: "Models"
            )

        guard let modelURL else {
            #if DEBUG
            print("📦 Expected GGUF file:", expectedFileName)
            print("❌ Bundle lookup failed for local embedding model.")
            #endif
            throw LocalEmbeddingError.modelMissing
        }
        #if DEBUG
        print("📦 Expected GGUF file:", expectedFileName)
        print("✅ Bundle lookup succeeded for local embedding model.")
        print("📦 Llama model path found:", modelURL.path)
        if let attributes = try? FileManager.default.attributesOfItem(atPath: modelURL.path),
           let bytes = attributes[.size] as? NSNumber {
            let mb = Double(truncating: bytes) / (1024 * 1024)
            print(String(format: "📦 GGUF file size: %.2f MB", mb))
            if mb < 10 {
                print("⚠️ GGUF model file may be incomplete.")
            }
        }
        if let handle = try? FileHandle(forReadingFrom: modelURL) {
            let headerData = try? handle.read(upToCount: 4)
            try? handle.close()
            if let headerData, headerData.count == 4,
               let header = String(data: headerData, encoding: .ascii) {
                print("📦 GGUF header:", header)
            }
        }
        #endif

        let loaded = try await pipeline.runEmbedding { [modelPath = modelURL.path, bridgeQueue, bridge] in
            bridgeQueue.sync {
                bridge.initModel(withPath: modelPath)
            }
        }

        guard loaded else {
            #if DEBUG
            print("❌ llama model init failed. reason:", bridge.lastFailureReason())
            print("❌ model pointer/context ready:", bridge.isModelReady())
            #endif
            throw LocalEmbeddingError.modelLoadFailed
        }
        #if DEBUG
        print("✅ Llama model loaded:", loaded)
        print("✅ model pointer/context ready:", bridge.isModelReady())
        #endif

        let resolvedDimensions = Int(bridge.embeddingDimensions())

        lock.lock()
        if resolvedDimensions > 0 {
            dimensions = resolvedDimensions
        }
        ready = true
        lock.unlock()

        #if DEBUG
        print("🧠 Embedding runtime: llama.cpp")
        print("📦 Embedding model identifier: \(modelIdentifier)")
        if dimensions > 0 {
            print("📐 Embedding dimensions: \(dimensions)")
        } else {
            print("📐 Embedding dimensions pending first embedding output.")
        }
        #endif

        #if DEBUG
        if dimensions == 0 {
            // Some llama.cpp builds don't report embedding size until first decode.
            _ = try await embed(text: "test")
        }
        #endif
    }

    func embed(text: String) async throws -> [Float] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw LocalEmbeddingError.emptyInput
        }
        lock.lock()
        let isReady = ready
        let currentDimensions = dimensions
        lock.unlock()
        guard isReady else {
            throw LocalEmbeddingError.modelNotReady
        }

        let data = try await pipeline.runEmbedding { [bridgeQueue, bridge] in
            bridgeQueue.sync {
                bridge.embedText(trimmed)
            }
        }

        guard let data, !data.isEmpty else {
            #if DEBUG
            print("❌ llama embed returned empty data. reason:", bridge.lastFailureReason())
            #endif
            throw LocalEmbeddingError.embeddingFailed
        }

        let vector = ThoughtEmbedding.dataToVector(data)
        guard !vector.isEmpty else {
            #if DEBUG
            print("⚠️ Llama model loaded but embedding output is empty.")
            #endif
            throw LocalEmbeddingError.embeddingFailed
        }

        #if DEBUG
        print("📐 Raw embedding vector count: \(vector.count)")
        #endif

        if currentDimensions == 0 {
            lock.lock()
            dimensions = vector.count
            lock.unlock()
        } else if vector.count != currentDimensions {
            throw LocalEmbeddingError.invalidDimensions
        }

        #if DEBUG
        print("📐 Embedding dimensions: \(dimensions)")
        #endif
        return EmbeddingMath.normalize(vector)
    }
}
