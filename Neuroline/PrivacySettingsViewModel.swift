import Foundation
import Combine

@MainActor
final class PrivacySettingsViewModel: ObservableObject {
    @Published var modelStatuses: [ModelStatusItem] = []
    @Published var storage: StorageUsageSnapshot = .init(thoughtsDatabaseBytes: 0, voiceFilesBytes: 0, bundledModelBytes: 0, totalBytes: 0)
    @Published var isLoading = false
    @Published var errorState: AppErrorState?
    @Published var exportURL: URL?
    @Published var showDeleteConfirmation = false
    @Published var toastMessage: String?
    @Published var notificationSettings: NeurolineNotificationSettings = .default

    private let modelStatusService: ModelStatusService
    private let storageUsageService: StorageUsageService
    private let deletionService: DataDeletionService
    private let exportService: DataExportService
    private let notificationManager: NotificationManager

    init(
        modelStatusService: ModelStatusService = ModelStatusService(),
        storageUsageService: StorageUsageService = StorageUsageService(),
        deletionService: DataDeletionService = DataDeletionService(),
        exportService: DataExportService = DataExportService(),
        notificationManager: NotificationManager = .shared
    ) {
        self.modelStatusService = modelStatusService
        self.storageUsageService = storageUsageService
        self.deletionService = deletionService
        self.exportService = exportService
        self.notificationManager = notificationManager
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        modelStatuses = await modelStatusService.loadStatus()
        storage = storageUsageService.loadUsage()
        notificationSettings = notificationManager.loadSettings()
    }

    func refreshStorage() {
        storage = storageUsageService.loadUsage()
    }

    func exportJSON() async {
        do {
            exportURL = try await exportService.exportAsJSON()
            errorState = nil
        } catch {
            errorState = AppErrorState(message: "I couldn’t create the export file. Please try again.", actionTitle: nil)
        }
    }

    func exportMarkdown() async {
        do {
            exportURL = try await exportService.exportAsMarkdown()
            errorState = nil
        } catch {
            errorState = AppErrorState(message: "I couldn’t create the export file. Please try again.", actionTitle: nil)
        }
    }

    func deleteAllData() async {
        do {
            try await deletionService.deleteAllUserData()
            toastMessage = "Local data deleted."
            refreshStorage()
            errorState = nil
        } catch {
            errorState = AppErrorState(message: "I couldn’t delete local data. Please try again.", actionTitle: nil)
        }
    }

    func formatBytes(_ bytes: Int64) -> String {
        storageUsageService.formatBytes(bytes)
    }

    func updateNotificationSettings(_ mutate: (inout NeurolineNotificationSettings) -> Void) async {
        var updated = notificationSettings
        let hadAnyEnabled = updated.hasAnyEnabled
        mutate(&updated)

        if !hadAnyEnabled && updated.hasAnyEnabled {
            let granted = await notificationManager.requestPermissionIfNeeded()
            if !granted {
                notificationSettings = notificationManager.loadSettings()
                errorState = AppErrorState(
                    message: "Notifications are off. Enable permission in iPhone Settings to receive reminders.",
                    actionTitle: nil
                )
                return
            }
        }

        notificationSettings = updated
        notificationManager.saveSettings(updated)
        await notificationManager.rescheduleAllFromSettings()
        errorState = nil
    }
}
