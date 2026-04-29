import Foundation
import Combine

@MainActor
final class ThoughtDetailViewModel: ObservableObject {
    @Published private(set) var thought: Thought
    @Published var linkedThoughts: [Thought] = []
    @Published var isLoadingLinkedMemories: Bool = false
    @Published var errorMessage: String?
    @Published var isDeleting: Bool = false
    @Published var showDeleteConfirmation: Bool = false
    @Published var isEditing: Bool = false
    @Published var editableContent: String = ""
    @Published var editableType: ThoughtType = .thought
    @Published var editableTagsText: String = ""
    @Published var isSavingEdit: Bool = false
    @Published var editErrorMessage: String?

    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine

    init(
        thought: Thought,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        memoryLinkRepository: MemoryLinkRepository = AppServices.shared.memoryLinkRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine = AppServices.shared.thoughtEnrichmentEngine
    ) {
        self.thought = thought
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
        resetEditableFields()
    }

    func loadLinkedMemories() async {
        isLoadingLinkedMemories = true
        defer { isLoadingLinkedMemories = false }
        do {
            linkedThoughts = try await memoryLinkRepository.fetchLinkedThoughts(for: thought.id)
            errorMessage = nil
            #if DEBUG
            print("🧠 Detail linked memories count id=\(thought.id) count=\(linkedThoughts.count)")
            #endif
        } catch {
            linkedThoughts = []
            errorMessage = "I couldn't load linked memories right now."
        }
    }

    func deleteThought() async -> Bool {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await thoughtRepository.deleteThought(id: thought.id)
            NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            #if DEBUG
            print("🧠 Detail delete success id=\(thought.id)")
            #endif
            return true
        } catch {
            errorMessage = "I couldn't delete this thought. Please try again."
            #if DEBUG
            print("🧠 Detail delete failed id=\(thought.id) error=\(error.localizedDescription)")
            #endif
            return false
        }
    }

    func startEditing() {
        #if DEBUG
        print("🧠 Detail edit started id=\(thought.id)")
        #endif
        resetEditableFields()
        editErrorMessage = nil
        isEditing = true
    }

    func cancelEditing() {
        resetEditableFields()
        editErrorMessage = nil
        isEditing = false
    }

    func saveEdits(onThoughtChanged: (() -> Void)?) async -> Bool {
        let trimmed = editableContent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            editErrorMessage = "Thought cannot be empty."
            return false
        }

        isSavingEdit = true
        defer { isSavingEdit = false }

        let parsedTags = TagEditingHelpers.parseTags(editableTagsText)
        let contentChanged = trimmed != thought.content
        let typeChanged = editableType != thought.type
        let tagsChanged = parsedTags != thought.tags

        do {
            let updated = try await thoughtRepository.updateThought(
                id: thought.id,
                content: trimmed,
                type: editableType,
                tags: parsedTags
            )
            thought = updated
            isEditing = false
            editErrorMessage = nil
            NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            onThoughtChanged?()
            #if DEBUG
            print("✅ Detail edit saved id=\(updated.id)")
            print("🧠 Detail edit changes content=\(contentChanged) type=\(typeChanged) tags=\(tagsChanged)")
            print("🧠 Detail re-enrichment started id=\(updated.id)")
            #endif
            Task.detached(priority: .utility) { [thoughtEnrichmentEngine] in
                await thoughtEnrichmentEngine.enrichThought(updated, preserveUserMetadata: true)
            }
            return true
        } catch {
            editErrorMessage = "I couldn’t save your changes. Please try again."
            return false
        }
    }

    private func resetEditableFields() {
        editableContent = thought.content
        editableType = thought.type
        editableTagsText = TagEditingHelpers.formatTags(thought.tags)
    }
}
