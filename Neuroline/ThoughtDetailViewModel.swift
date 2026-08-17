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
    @Published var showRemindMeSheet: Bool = false
    @Published var reminder: ThoughtReminder?
    @Published var isPinnedForWidget: Bool = false
    @Published var isOnLockScreen: Bool = false
    @Published var lockScreenPrivacy: ReminderPrivacyMode = .preferredDefault
    @Published var isSavingReminder: Bool = false
    @Published var showNotificationDeniedAlert: Bool = false
    @Published var showReplaceConfirmation: Bool = false
    @Published var pendingReplacementThought: Thought?
    @Published var showHomeScreenSetup: Bool = false
    @Published var showLiveActivitiesDisabledAlert: Bool = false

    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    private let remindMeService: ThoughtRemindMeService

    init(
        thought: Thought,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        memoryLinkRepository: MemoryLinkRepository = AppServices.shared.memoryLinkRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine = AppServices.shared.thoughtEnrichmentEngine,
        remindMeService: ThoughtRemindMeService = AppServices.shared.thoughtRemindMeService
    ) {
        self.thought = thought
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
        self.remindMeService = remindMeService
        resetEditableFields()
    }

    func loadRemindMeState() async {
        do {
            let state = try await remindMeService.loadState(for: thought.id)
            reminder = state.reminder
            isPinnedForWidget = state.isPinnedToHomeScreen
            isOnLockScreen = state.isOnLockScreen
            if state.isOnLockScreen {
                lockScreenPrivacy = state.lockScreenPrivacy
            }
        } catch {
            #if DEBUG
            print("[RemindMe] load_state_failed id=\(thought.id)")
            #endif
        }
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
            await remindMeService.prepareForDeletedThought(id: thought.id)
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
            await remindMeService.refreshHomeScreenSnapshot(for: updated)
            await remindMeService.refreshLockScreen(for: updated)
            await remindMeService.refreshScheduledNotification(for: updated)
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

    func setHomeScreenPinned(_ pinned: Bool) async -> Bool {
        do {
            try await remindMeService.setHomeScreenPinned(pinned, thought: thought, privacyMode: .showExcerpt)
            isPinnedForWidget = pinned
            return true
        } catch {
            errorMessage = "I couldn't update the Home Screen widget. Please try again."
            return false
        }
    }

    func requestLockScreen() async -> LockScreenRequestResult? {
        do {
            let result = try await remindMeService.requestLockScreen(for: thought, privacyMode: lockScreenPrivacy)
            switch result {
            case .enabled:
                isOnLockScreen = true
                persistPrivacyPreference()
            case .alreadyEnabled:
                isOnLockScreen = true
            case .needsReplacement(let current):
                pendingReplacementThought = current
                showReplaceConfirmation = true
            case .activitiesDisabled:
                showLiveActivitiesDisabledAlert = true
            }
            return result
        } catch LiveReminderError.activitiesDisabled {
            showLiveActivitiesDisabledAlert = true
            return .activitiesDisabled
        } catch {
            errorMessage = "I couldn't keep this thought on the Lock Screen. Please try again."
            return nil
        }
    }

    func confirmReplaceLockScreen() async -> Bool {
        do {
            try await remindMeService.replaceLockScreen(with: thought, privacyMode: lockScreenPrivacy)
            isOnLockScreen = true
            pendingReplacementThought = nil
            persistPrivacyPreference()
            return true
        } catch LiveReminderError.activitiesDisabled {
            showLiveActivitiesDisabledAlert = true
            return false
        } catch {
            errorMessage = "I couldn't keep this thought on the Lock Screen. Please try again."
            return false
        }
    }

    func updateLockScreenPrivacy(_ mode: ReminderPrivacyMode) async {
        lockScreenPrivacy = mode
        persistPrivacyPreference()
        guard isOnLockScreen else { return }
        do {
            try await remindMeService.updateLockScreenPrivacy(mode, thought: thought)
        } catch {
            errorMessage = "I couldn't update Lock Screen privacy. Please try again."
        }
    }

    func removeLockScreen() async -> Bool {
        do {
            try await remindMeService.removeLockScreen()
            isOnLockScreen = false
            return true
        } catch {
            errorMessage = "I couldn't remove this from the Lock Screen. Please try again."
            return false
        }
    }

    func saveReminder(
        at date: Date,
        privacyMode: ReminderPrivacyMode
    ) async -> Bool {
        isSavingReminder = true
        defer { isSavingReminder = false }

        let status = await AppServices.shared.reminderNotificationService.requestAuthorizationIfNeeded()
        guard status == .authorized else {
            showNotificationDeniedAlert = true
            return false
        }

        do {
            reminder = try await remindMeService.saveReminder(
                for: thought,
                at: date,
                privacyMode: privacyMode
            )
            UserDefaults.standard.set(privacyMode.rawValue, forKey: WidgetSharedStorage.lastPrivacyModeKey)
            return true
        } catch ReminderNotificationError.invalidDate {
            errorMessage = "Choose a time in the future."
            return false
        } catch {
            errorMessage = "I couldn't save this reminder. Please try again."
            return false
        }
    }

    func removeScheduledReminder() async -> Bool {
        do {
            try await remindMeService.removeReminder(for: thought.id)
            reminder = nil
            return true
        } catch {
            errorMessage = "I couldn't remove this reminder. Please try again."
            return false
        }
    }

    var remindMeIcon: String {
        if isOnLockScreen { return "lock.rectangle" }
        if isPinnedForWidget { return "rectangle.grid.1x2" }
        if reminder != nil { return "bell.fill" }
        return "bell"
    }

    var remindMeTitle: String {
        let lines = activeRemindMeLines
        if lines.count == 1 { return lines[0] }
        return "Remind me"
    }

    var remindMeStatusLines: [String] {
        let lines = activeRemindMeLines
        if lines.isEmpty {
            return ["Bring this thought back later"]
        }
        if lines.count == 1 {
            return []
        }
        return lines
    }

    private var activeRemindMeLines: [String] {
        var lines: [String] = []
        if isPinnedForWidget { lines.append("Home Screen") }
        if isOnLockScreen { lines.append("On Lock Screen") }
        if let reminder {
            lines.append(ThoughtReminderFormatting.relativeDateTime(reminder.scheduledAt))
        }
        return lines
    }

    private func persistPrivacyPreference() {
        UserDefaults.standard.set(lockScreenPrivacy.rawValue, forKey: WidgetSharedStorage.lastPrivacyModeKey)
    }

    private func resetEditableFields() {
        editableContent = thought.content
        editableType = thought.type
        editableTagsText = TagEditingHelpers.formatTags(thought.tags)
    }
}
