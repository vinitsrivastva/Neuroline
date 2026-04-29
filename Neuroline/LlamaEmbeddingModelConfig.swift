import Foundation

enum LlamaEmbeddingModelConfig {
    // Required:
    // Add bge-small-en-v1.5-q8_0.gguf to the Xcode project under Models/
    // and ensure it is included in the app target's Copy Bundle Resources.
    //Embedding model:
    //bge-small-en-v1.5-q8_0.gguf
    //Used for semantic recall and memory links.
    static let fileName = "bge-small-en-v1.5-q8_0"
    static let fileExtension = "gguf"
    static let modelIdentifier = "llama.cpp:bge-small-en-v1.5-q8_0"
}
