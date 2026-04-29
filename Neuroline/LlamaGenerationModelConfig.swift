import Foundation

enum LlamaGenerationModelConfig {
    // Bundled local generative model.
    // This is separate from the BGE embedding model.
    // BGE should never be used for text generation.
    static let fileName = "SmolLM2-360M-Instruct-Q4_K_M"
    static let fileExtension = "gguf"
    static let modelIdentifier = "llama.cpp:SmolLM2-360M-Instruct-Q4_K_M"
}
