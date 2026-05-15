import Combine
import Foundation

/// Identifiable token for `.sheet(item:)` presentation from shared imports.
struct PendingSharePayloadID: Identifiable, Equatable {
    let id: UUID
}

/// Drives Share Import sheets from SceneDelegate URL handling.
@MainActor
final class ShareImportCoordinator: ObservableObject {
    static let shared = ShareImportCoordinator()

    /// When non-nil, the app presents ``ImportedShareReviewView``.
    @Published var presentedPayload: PendingSharePayloadID?

    private init() {}

    func presentPayload(id: UUID) {
        clearPendingPayloadMarker()
        presentedPayload = PendingSharePayloadID(id: id)
    }

    func dismissPresentation() {
        presentedPayload = nil
    }

    /// If the share extension persisted a payload but `neuroline://` open failed or the URL was dropped on cold launch, resume from App Group defaults.
    func consumeQueuedPayloadIfNeeded() {
        guard presentedPayload == nil else { return }

        guard let defs = UserDefaults(suiteName: SharedImportConstants.appGroupIdentifier),
              let raw = defs.string(forKey: SharedImportConstants.pendingPayloadUserDefaultsKey),
              let id = UUID(uuidString: raw) else {
            return
        }

        guard SharedImportPayloadStore.loadPendingPayload(id: id) != nil else {
            #if DEBUG
            print("[ShareImport] queued payload missing on disk id=\(id) container=\(SharedImportPayloadStore.containerURL()?.path ?? "nil")")
            #endif
            clearPendingPayloadMarker()
            return
        }

        presentPayload(id: id)
    }

    private func clearPendingPayloadMarker() {
        guard let defs = UserDefaults(suiteName: SharedImportConstants.appGroupIdentifier) else { return }
        defs.removeObject(forKey: SharedImportConstants.pendingPayloadUserDefaultsKey)
        defs.synchronize()
    }
}
