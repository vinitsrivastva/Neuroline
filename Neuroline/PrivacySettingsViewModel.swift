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
    @Published var notificationAuthorizationStatus: NotificationAuthorizationStatus = .notDetermined
    @Published var dailyThoughtReminderEnabled = false
    @Published var dailyThoughtReminderTime = Date()
    @Published var isUpdatingReminder = false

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
        await refreshReminderState()
    }

    func refreshReminderState() async {
        notificationAuthorizationStatus = await notificationManager.checkAuthorizationStatus()
        dailyThoughtReminderEnabled = notificationManager.isDailyThoughtReminderEnabled
        dailyThoughtReminderTime = reminderDate(
            hour: notificationManager.dailyThoughtReminderHour,
            minute: notificationManager.dailyThoughtReminderMinute
        )
    }

    func requestNotificationPermissionFromSettings() async {
        let granted = await notificationManager.requestAuthorization()
        await refreshReminderState()
        if !granted {
            errorState = AppErrorState(
                message: "Notifications are off. Enable permission in iPhone Settings to receive reminders.",
                actionTitle: nil
            )
        } else {
            errorState = nil
        }
    }

    func setDailyThoughtReminderEnabled(_ enabled: Bool) async {
        guard !isUpdatingReminder else { return }
        isUpdatingReminder = true
        defer { isUpdatingReminder = false }

        if enabled {
            let status = await notificationManager.checkAuthorizationStatus()
            switch status {
            case .notDetermined:
                let granted = await notificationManager.requestAuthorization()
                await refreshReminderState()
                guard granted else {
                    dailyThoughtReminderEnabled = false
                    errorState = AppErrorState(
                        message: "Notifications are off. Enable permission in iPhone Settings to receive reminders.",
                        actionTitle: nil
                    )
                    return
                }
            case .denied:
                dailyThoughtReminderEnabled = false
                errorState = AppErrorState(
                    message: "Notifications Disabled. Enable notifications from iOS Settings to receive reminders.",
                    actionTitle: nil
                )
                return
            case .authorized:
                break
            }

            let components = Calendar.current.dateComponents([.hour, .minute], from: dailyThoughtReminderTime)
            let hour = components.hour ?? notificationManager.dailyThoughtReminderHour
            let minute = components.minute ?? notificationManager.dailyThoughtReminderMinute
            await notificationManager.scheduleDailyReminder(hour: hour, minute: minute)
            dailyThoughtReminderEnabled = true
            errorState = nil
        } else {
            notificationManager.cancelDailyReminder()
            dailyThoughtReminderEnabled = false
            errorState = nil
        }
    }

    func updateDailyThoughtReminderTime(_ date: Date) async {
        dailyThoughtReminderTime = date
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = components.hour ?? 20
        let minute = components.minute ?? 30
        notificationManager.setDailyThoughtReminderTime(hour: hour, minute: minute)

        guard dailyThoughtReminderEnabled else { return }
        guard await notificationManager.checkAuthorizationStatus() == .authorized else { return }
        await notificationManager.scheduleDailyReminder(hour: hour, minute: minute)
    }

    #if DEBUG
    func sendTestNotification() async {
        let status = await notificationManager.checkAuthorizationStatus()
        if status == .notDetermined {
            let granted = await notificationManager.requestAuthorization()
            await refreshReminderState()
            guard granted else {
                errorState = AppErrorState(
                    message: "Allow notifications to preview a test reminder.",
                    actionTitle: nil
                )
                return
            }
        } else if status == .denied {
            errorState = AppErrorState(
                message: "Notifications Disabled. Enable notifications from iOS Settings to receive reminders.",
                actionTitle: nil
            )
            return
        }

        let scheduled = await notificationManager.scheduleTestNotification()
        if scheduled {
            toastMessage = "Test reminder will arrive in a few seconds."
            errorState = nil
        } else {
            errorState = AppErrorState(
                message: "Couldn’t schedule a test reminder. Please try again.",
                actionTitle: nil
            )
        }
    }
    #endif

    func openNotificationSettings() {
        notificationManager.openAppSettings()
    }

    private func reminderDate(hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components) ?? Date()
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
