import Combine
import Foundation

@MainActor
final class TypedThoughtCaptureViewModel: ObservableObject {
    @Published var text = ""
    @Published var isSaving = false
    @Published var errorMessage: String?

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
            let content = trimmedText
            let savedThought = try await thoughtRepository.createThought(
                content: content,
                source: .text,
                type: .thought,
                tags: [],
                summary: nil,
                voiceNote: nil
            )
            #if DEBUG
            print("Saved thought id=\(savedThought.id) source=\(savedThought.source.rawValue) type=\(savedThought.type.rawValue) tags=\(savedThought.tags.joined(separator: ",")) createdAt=\(savedThought.createdAt.timeIntervalSince1970)")
            #endif
            Task.detached(priority: .utility) { [thoughtEnrichmentEngine] in
                await thoughtEnrichmentEngine.enrichThought(savedThought)
            }
            NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            text = ""
            return true
        } catch {
            errorMessage = "I couldn't save this thought locally. Please try again."
            return false
        }
    }
}
