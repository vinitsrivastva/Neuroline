import Foundation
import Combine
#if canImport(RevenueCat)
import RevenueCat
#endif

@MainActor
final class PrivacySettingsViewModel: ObservableObject {
    @Published var modelStatuses: [ModelStatusItem] = []
    @Published var storage: StorageUsageSnapshot = .init(thoughtsDatabaseBytes: 0, voiceFilesBytes: 0, bundledModelBytes: 0, totalBytes: 0)
    @Published var isLoading = false
    @Published var errorState: AppErrorState?
    @Published var exportURL: URL?
    @Published var showDeleteConfirmation = false
    @Published var toastMessage: String?
    @Published var isRestoringPurchases = false
    @Published var notificationSettings: NeurolineNotificationSettings = .default

    private let modelStatusService: ModelStatusService
    private let storageUsageService: StorageUsageService
    private let deletionService: DataDeletionService
    private let exportService: DataExportService
    private let notificationManager: NotificationManager
    private let entitlementIdentifiers = ["Neuroline Pro", "neuroline_pro"]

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

    func restorePurchases() async {
        guard !isRestoringPurchases else { return }
        isRestoringPurchases = true
        defer { isRestoringPurchases = false }
        errorState = nil
        toastMessage = nil

        #if canImport(RevenueCat)
        do {
            let info = try await Purchases.shared.restorePurchases()
            let hasNamedEntitlement = entitlementIdentifiers.contains { key in
                info.entitlements[key]?.isActive == true
            }
            let hasAnyActiveEntitlement = !info.entitlements.active.isEmpty
            let isActive = hasNamedEntitlement || hasAnyActiveEntitlement
            UserDefaults.standard.set(isActive, forKey: "neuroline.isPro")

            if isActive {
                toastMessage = "Your Neuroline access has been restored."
            } else {
                errorState = AppErrorState(
                    message: "No previous purchases were found for this Apple account.",
                    actionTitle: nil
                )
            }
            #if DEBUG
            print("[Settings] restore finished active=\(isActive)")
            #endif
        } catch {
            errorState = AppErrorState(
                message: "We couldn’t restore purchases right now. Please try again.",
                actionTitle: nil
            )
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "settings", "stage": "restore"])
            #if DEBUG
            print("[Settings] restore failed: \(error.localizedDescription)")
            #endif
        }
        #else
        errorState = AppErrorState(
            message: "We couldn’t restore purchases right now. Please try again.",
            actionTitle: nil
        )
        #endif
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
