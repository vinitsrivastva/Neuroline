import Foundation
import Combine

@MainActor
final class IntentionsViewModel: ObservableObject {
    @Published var openIntentions: [DetectedIntention] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var reflectingIntention: DetectedIntention?
    @Published var reflectionDraft = ""
    @Published var isSavingReflection = false

    private let intentionDetectionService: IntentionDetectionService

    init(intentionDetectionService: IntentionDetectionService = AppServices.shared.intentionDetectionService) {
        self.intentionDetectionService = intentionDetectionService
    }

    func loadOpenIntentions() async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }

        do {
            openIntentions = try await intentionDetectionService.fetchOpenIntentions()
            errorMessage = nil
        } catch {
            openIntentions = []
            errorMessage = "Couldn't load your intentions right now."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "intentions", "stage": "load"])
        }
    }

    func markCompleted(_ intention: DetectedIntention) async {
        do {
            try await intentionDetectionService.markCompleted(id: intention.id)
            openIntentions.removeAll { $0.id == intention.id }
        } catch {
            errorMessage = "Couldn't mark this intention completed."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "intentions", "stage": "complete"])
        }
    }

    func markDismissed(_ intention: DetectedIntention) async {
        do {
            try await intentionDetectionService.markDismissed(id: intention.id)
            openIntentions.removeAll { $0.id == intention.id }
        } catch {
            errorMessage = "Couldn't dismiss this intention."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "intentions", "stage": "dismiss"])
        }
    }

    func beginReflection(for intention: DetectedIntention) {
        reflectingIntention = intention
        reflectionDraft = ""
    }

    func followUpPrompt(for intention: DetectedIntention) -> String {
        intentionDetectionService.followUpPrompt(for: intention)
    }

    func saveReflection() async -> Bool {
        guard let intention = reflectingIntention else { return false }
        isSavingReflection = true
        defer { isSavingReflection = false }

        do {
            _ = try await intentionDetectionService.saveReflection(
                intention: intention,
                answerText: reflectionDraft
            )
            reflectingIntention = nil
            reflectionDraft = ""
            NotificationCenter.default.post(
                name: .thoughtsDidChange,
                object: nil,
                userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
            )
            return true
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save your reflection."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "intentions", "stage": "reflect"])
            return false
        }
    }

    func daysSinceMentioned(_ intention: DetectedIntention) -> Int {
        max(
            1,
            Calendar.current.dateComponents([.day], from: intention.createdAt, to: Date()).day ?? 1
        )
    }

    func isFollowUpDue(_ intention: DetectedIntention) -> Bool {
        Date() >= intention.suggestedFollowUpDate
    }
}
