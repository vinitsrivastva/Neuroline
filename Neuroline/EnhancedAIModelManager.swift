import Foundation
import Combine

@MainActor
final class EnhancedAIModelManager: ObservableObject {
    static let shared = EnhancedAIModelManager()

    /// Flip to true when ANEMLL / Qwen runtime is wired to the installed model file.
    static let isRuntimeReady = false

    @Published private(set) var state: EnhancedAIModelState = .notAvailable
    @Published private(set) var downloadProgress: Double = 0
    @Published var pendingWiFiConfirmation = false

    let metadata = EnhancedAIModelMetadata.preview

    private let installedKey = "neuroline.enhancedAI.installed"
    private let failedMessageKey = "neuroline.enhancedAI.lastFailure"
    private var downloadTask: Task<Void, Never>?

    private init() {
        refreshState()
    }

    func refreshState() {
        if let failure = UserDefaults.standard.string(forKey: failedMessageKey), !failure.isEmpty {
            state = .failed(message: failure)
            return
        }

        if UserDefaults.standard.bool(forKey: installedKey) {
            state = .installed
            return
        }

        guard deviceMeetsRequirements else {
            state = .notAvailable
            return
        }

        state = .availableToDownload
    }

    var deviceMeetsRequirements: Bool {
        guard meetsIOSRequirement else { return false }
        return EnhancedAIDeviceCapability.currentTier >= metadata.minimumDeviceTier
    }

    var meetsIOSRequirement: Bool {
        let required = metadata.requiredIOSVersion.split(separator: ".").compactMap { Int($0) }
        let current = ProcessInfo.processInfo.operatingSystemVersion
        let currentParts = [current.majorVersion, current.minorVersion, current.patchVersion]
        for (index, part) in required.enumerated() {
            let currentPart = index < currentParts.count ? currentParts[index] : 0
            if currentPart < part { return false }
            if currentPart > part { return true }
        }
        return true
    }

    func requestDownload(isPro: Bool) {
        guard isPro else { return }
        guard case .availableToDownload = state else {
            if case .failed = state {
                pendingWiFiConfirmation = true
            }
            return
        }
        pendingWiFiConfirmation = true
    }

    func confirmDownloadOnCurrentNetwork(isPro: Bool) async {
        pendingWiFiConfirmation = false
        guard isPro else { return }

        downloadTask?.cancel()
        downloadTask = Task { [weak self] in
            await self?.runPlaceholderDownload()
        }
    }

    func cancelPendingDownloadConfirmation() {
        pendingWiFiConfirmation = false
    }

    func retryDownload(isPro: Bool) {
        UserDefaults.standard.removeObject(forKey: failedMessageKey)
        state = deviceMeetsRequirements ? .availableToDownload : .notAvailable
        requestDownload(isPro: isPro)
    }

    private func runPlaceholderDownload() async {
        UserDefaults.standard.removeObject(forKey: failedMessageKey)
        state = .downloading(progress: 0)
        downloadProgress = 0

        // Product-layer placeholder only — no real model bytes are fetched yet.
        let steps = 20
        for step in 1...steps {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: 120_000_000)
            let progress = Double(step) / Double(steps)
            downloadProgress = progress
            state = .downloading(progress: progress)
        }

        guard !Task.isCancelled else { return }

        UserDefaults.standard.set(true, forKey: installedKey)
        downloadProgress = 1
        state = .installed

        #if DEBUG
        print("[EnhancedAI] placeholder_download_complete runtimeReady=\(Self.isRuntimeReady)")
        #endif
    }

    #if DEBUG
    func debugResetInstallation() {
        downloadTask?.cancel()
        UserDefaults.standard.removeObject(forKey: installedKey)
        UserDefaults.standard.removeObject(forKey: failedMessageKey)
        downloadProgress = 0
        refreshState()
    }

    func debugSimulateFailure(_ message: String) {
        downloadTask?.cancel()
        UserDefaults.standard.set(false, forKey: installedKey)
        UserDefaults.standard.set(message, forKey: failedMessageKey)
        state = .failed(message: message)
    }
    #endif
}

enum EnhancedAIDeviceCapability {
    static var currentTier: EnhancedAIDeviceTier {
        let model = machineIdentifier.lowercased()
        if model.contains("iphone16")
            || model.contains("iphone15")
            || model.contains("iphone14")
            || model.contains("ipad16")
            || model.contains("ipad15")
            || model.contains("ipad14") {
            return .a15OrNewer
        }
        #if targetEnvironment(simulator)
        return .a15OrNewer
        #endif
        return .a14OrOlder
    }

    private static var machineIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
    }
}
