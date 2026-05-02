import Foundation

struct PlanLimits: Equatable, Sendable {
    let maxThoughts: Int
    let recallPerDay: Int
    let reflectionRefreshesPerWeek: Int
}

enum PlanLimitsProvider {
    static func effectiveLimits(from config: AppRemoteConfig) -> PlanLimits {
        PlanLimits(
            maxThoughts: max(0, config.freeMaxThoughts),
            recallPerDay: max(0, config.freeRecallPerDay),
            reflectionRefreshesPerWeek: max(0, config.freeReflectionPerWeek)
        )
    }

    /// Free Starter enforcement is active (Pro users never capped here).
    static func shouldEnforceFreeStarterLimits(isPro: Bool, config: AppRemoteConfig) -> Bool {
        !isPro && config.freeStarterEnabled
    }

    static func canAddThought(currentCount: Int, isPro: Bool, config: AppRemoteConfig) -> Bool {
        guard shouldEnforceFreeStarterLimits(isPro: isPro, config: config) else { return true }
        let max = effectiveLimits(from: config).maxThoughts
        guard max > 0 else { return false }
        return currentCount < max
    }

    static func canCommitImport(
        existingThoughtCount: Int,
        importCount: Int,
        isPro: Bool,
        config: AppRemoteConfig
    ) -> Bool {
        guard shouldEnforceFreeStarterLimits(isPro: isPro, config: config) else { return true }
        let max = effectiveLimits(from: config).maxThoughts
        guard max > 0 else { return false }
        return existingThoughtCount + importCount <= max
    }

    /// Free Recall daily cap from Remote Config (`SemanticRecallMemoryOS` tracks usage in `@AppStorage`).
    static func freeDailyRecallCap(isPro: Bool, config: AppRemoteConfig) -> Int {
        guard shouldEnforceFreeStarterLimits(isPro: isPro, config: config) else { return Int.max }
        return max(0, effectiveLimits(from: config).recallPerDay)
    }
}

extension PlanLimitsProvider {
    static func starterMarketingLines(config: AppRemoteConfig) -> [String] {
        guard config.freeStarterEnabled else {
            return [
                "Voice capture",
                "Private timeline",
                "Building your memory space",
                "Export or delete anytime"
            ]
        }
        let limits = effectiveLimits(from: config)
        return [
            "Capture up to \(limits.maxThoughts) thoughts",
            "Voice capture",
            "Private timeline",
            limits.recallPerDay == 1
                ? "1 memory recall per day"
                : "\(limits.recallPerDay) memory recalls per day",
            limits.reflectionRefreshesPerWeek == 1
                ? "1 reflection refresh per week"
                : "\(limits.reflectionRefreshesPerWeek) reflection refreshes per week",
            "Export or delete anytime"
        ]
    }
}
