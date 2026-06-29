import Foundation

enum EnhancedAIDeviceTier: String, Codable, CaseIterable, Comparable {
    case a14OrOlder
    case a15OrNewer

    private var rank: Int {
        switch self {
        case .a14OrOlder: return 0
        case .a15OrNewer: return 1
        }
    }

    static func < (lhs: EnhancedAIDeviceTier, rhs: EnhancedAIDeviceTier) -> Bool {
        lhs.rank < rhs.rank
    }

    var displayName: String {
        switch self {
        case .a14OrOlder:
            return "A14 or older"
        case .a15OrNewer:
            return "A15 or newer"
        }
    }
}

enum EnhancedAIModelFeature {
    /// Flip to `true` when the Enhanced AI settings card should appear in Privacy & Settings.
    static let showsSettingsSection = false
}

struct EnhancedAIModelMetadata: Equatable {
    let modelName: String
    let modelVersion: String
    let downloadSizeBytes: Int64
    let requiredIOSVersion: String
    let minimumDeviceTier: EnhancedAIDeviceTier

    static let preview = EnhancedAIModelMetadata(
        modelName: "Neuroline Enhanced",
        modelVersion: "1.0.0-preview",
        downloadSizeBytes: 1_200_000_000,
        requiredIOSVersion: "17.0",
        minimumDeviceTier: .a15OrNewer
    )

    var formattedDownloadSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: downloadSizeBytes)
    }
}

enum EnhancedAIModelState: Equatable {
    case notAvailable
    case availableToDownload
    case downloading(progress: Double)
    case installed
    case failed(message: String)

    var isDownloading: Bool {
        if case .downloading = self { return true }
        return false
    }
}
