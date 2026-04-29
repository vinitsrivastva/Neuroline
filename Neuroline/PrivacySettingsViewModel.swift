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

    private let modelStatusService: ModelStatusService
    private let storageUsageService: StorageUsageService
    private let deletionService: DataDeletionService
    private let exportService: DataExportService

    init(
        modelStatusService: ModelStatusService = ModelStatusService(),
        storageUsageService: StorageUsageService = StorageUsageService(),
        deletionService: DataDeletionService = DataDeletionService(),
        exportService: DataExportService = DataExportService()
    ) {
        self.modelStatusService = modelStatusService
        self.storageUsageService = storageUsageService
        self.deletionService = deletionService
        self.exportService = exportService
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        modelStatuses = await modelStatusService.loadStatus()
        storage = storageUsageService.loadUsage()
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
}
