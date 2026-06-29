import Foundation

/// Product-level AI provider selection for Neuroline features.
enum NeurolineAIProvider: String, Codable, CaseIterable {
    case appleFoundation
    case enhancedLocal

    var displayName: String {
        switch self {
        case .appleFoundation:
            return "Apple Foundation"
        case .enhancedLocal:
            return "Enhanced On-Device Model"
        }
    }
}

enum NeurolineAIProviderResolver {
    /// Active provider for inference. Defaults to Apple Foundation until enhanced runtime is ready.
    static func activeProvider(
        enhancedModelInstalled: Bool,
        isPro: Bool
    ) -> NeurolineAIProvider {
        guard isPro, enhancedModelInstalled, EnhancedAIModelManager.isRuntimeReady else {
            return .appleFoundation
        }
        return .enhancedLocal
    }

    static var defaultProvider: NeurolineAIProvider {
        .appleFoundation
    }
}
