import Foundation

enum LocalGenerationRuntimeConfig {
    static let useLocalGenerativeModel = true
    static let allowTemplateFallback = true
    static let maxPromptCharacters = 6000
    static let defaultMaxTokens = 160
    static let defaultTemperature = 0.2
}
