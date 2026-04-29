import Foundation

enum LlamaGenerationModelConfig {
    // This is the local generative model.
    // It is separate from the BGE embedding model.
    // BGE should never be used for text generation.
    static let fileName = "qwen2.5-0.5b-instruct-q4_k_m"
    static let fileExtension = "gguf"
    static let modelIdentifier = "llama.cpp:qwen2.5-0.5b-instruct-q4_k_m"
}
