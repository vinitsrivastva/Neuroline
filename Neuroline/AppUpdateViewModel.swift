import Foundation
import Combine

@MainActor
final class AppUpdateViewModel: ObservableObject {
    @Published private(set) var state: AppUpdateState = .none

    var isForceActive: Bool {
        if case .force = state { return true }
        return false
    }

    private let service: VersionUpdateService
    private var hasShownSoftUpdateInSession = false

    init(service: VersionUpdateService = .shared) {
        self.service = service
    }

    func loadOnLaunchIfNeeded() async {
        await refresh()
    }

    func refresh() async {
        let evaluated = await service.evaluateUpdateState()
        switch evaluated {
        case .none:
            state = .none
        case .force:
            state = evaluated
        case .soft:
            // Keep soft hidden after the user has already dismissed/handled it in this session.
            guard !hasShownSoftUpdateInSession else {
                state = .none
                return
            }
            state = evaluated
        }
    }

    func dismissSoftIfAllowed() {
        guard case .soft = state else { return }
        hasShownSoftUpdateInSession = true
        state = .none
    }

    func updateNow() {
        if case .soft = state {
            hasShownSoftUpdateInSession = true
        }
        service.openAppStore()
    }
}
