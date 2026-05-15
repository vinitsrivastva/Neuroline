import Combine
import Foundation

@MainActor
final class TypedThoughtCaptureViewModel: ObservableObject {
    @Published var text = ""
    @Published var isSaving = false
    @Published var errorMessage: String?
    @Published var showUpgradePaywall = false

    private let thoughtRepository: ThoughtRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine

    init(
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine = AppServices.shared.thoughtEnrichmentEngine
    ) {
        self.thoughtRepository = thoughtRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
    }

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSave: Bool {
        !trimmedText.isEmpty && !isSaving
    }

    func save() async -> Bool {
        guard canSave else { return false }

        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            #if DEBUG
            print("save tapped main_thread=\(Thread.isMainThread)")
            print("DB save started main_thread=\(Thread.isMainThread)")
            #endif
            let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
            let rc = await MainActor.run { RemoteConfigService.shared.config }
            let currentCount = try await thoughtRepository.countThoughts()
            guard PlanLimitsProvider.canAddThought(currentCount: currentCount, isPro: isPro, config: rc) else {
                CrashReportingService.shared.log("typed_capture_blocked_thought_quota")
                let message = "You’ve reached your Free Starter memory space. Upgrade to capture more privately."
                errorMessage = message
                MemoryToastCenter.shared.showError(message)
                showUpgradePaywall = true
                return false
            }

            let content = trimmedText
            let savedThought = try await thoughtRepository.createThought(
                content: content,
                source: .text,
                type: .thought,
                tags: [],
                summary: nil,
                voiceNote: nil,
                attachment: nil
            )
            #if DEBUG
            print("DB save completed thoughtId=\(savedThought.id) main_thread=\(Thread.isMainThread)")
            print("Saved thought id=\(savedThought.id) source=\(savedThought.source.rawValue) type=\(savedThought.type.rawValue) tags=\(savedThought.tags.joined(separator: ",")) createdAt=\(savedThought.createdAt.timeIntervalSince1970)")
            #endif

            thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: savedThought.id)

            NotificationCenter.default.post(
                name: .thoughtsDidChange,
                object: nil,
                userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
            )
            text = ""
            MemoryToastCenter.shared.showSuccess()
            return true
        } catch {
            let message = "I couldn't save this thought locally. Please try again."
            errorMessage = message
            MemoryToastCenter.shared.showError(message)
            return false
        }
    }
}
