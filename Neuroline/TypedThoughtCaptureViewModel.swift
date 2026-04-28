import Combine
import Foundation

@MainActor
final class TypedThoughtCaptureViewModel: ObservableObject {
    @Published var text = ""
    @Published var isSaving = false
    @Published var errorMessage: String?

    private let thoughtRepository: ThoughtRepository

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        self.thoughtRepository = thoughtRepository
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
            let content = trimmedText
            let classification = ThoughtLocalClassifier.classify(content: content)
            _ = try await thoughtRepository.createThought(
                content: content,
                source: .text,
                type: classification.type,
                tags: classification.tags,
                summary: nil,
                voiceNote: nil
            )
            NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            text = ""
            return true
        } catch {
            errorMessage = "I couldn't save this thought locally. Please try again."
            return false
        }
    }
}
