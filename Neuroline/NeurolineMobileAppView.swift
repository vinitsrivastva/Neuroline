import SwiftUI

struct NeurolineMobileAppView: View {
    @State private var selectedPage: MainScreen = .capture
    @ObservedObject private var notificationRouting = NotificationRoutingStore.shared
    @ObservedObject private var captureNavigation = CaptureNavigationStore.shared
    @AppStorage("neuroline.isPro") private var isPro = false
    @State private var showNotificationPreview = false

    var body: some View {
        let tabContainer = TabView(selection: $selectedPage) {
            Tab("Capture", systemImage: "mic.fill", value: .capture) {
                VoiceCaptureMemoryOS()
            }

            Tab("Timeline", systemImage: "timeline.selection", value: .timeline) {
                MemoryStreamView()
            }

            Tab("Intentions", systemImage: "flag.fill", value: .intentions) {
                IntentionsMemoryOS()
            }

            Tab("Reflection", systemImage: "sparkles", value: .reflection) {
                ReflectionMemoryOS(onOpenSettings: {
                    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                        selectedPage = .settings
                    }
                })
            }

            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                PrivacySettingsView(showsDoneButton: false)
            }

            if #available(iOS 26.0, *) {
                Tab("Recall", systemImage: "magnifyingglass", value: .recall, role: .search) {
                    SemanticRecallMemoryOS()
                }
            } else {
                Tab("Recall", systemImage: "magnifyingglass", value: .recall) {
                    SemanticRecallMemoryOS()
                }
            }
        }

        tabContainer
            .animation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.slow), value: selectedPage)
            .onAppear {
                reportCrashlyticsScreen(selectedPage)
                if UserDefaults.standard.bool(forKey: OnboardingStateStore.openCaptureOnLaunchKey) {
                    UserDefaults.standard.set(false, forKey: OnboardingStateStore.openCaptureOnLaunchKey)
                    selectedPage = .capture
                    CaptureNavigationStore.shared.open(.voice)
                }
            }
            .onChange(of: selectedPage) { _, new in reportCrashlyticsScreen(new) }
            .onChange(of: captureNavigation.pendingIntent) { _, intent in
                guard intent != nil else { return }
                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                    selectedPage = .capture
                }
            }
            .onChange(of: notificationRouting.pendingIntent) { _, intent in
                guard let intent else { return }
                switch intent {
                case .openPaid(let target):
                    guard isPro else {
                        showNotificationPreview = true
                        notificationRouting.clear()
                        return
                    }
                    switch target {
                    case .reflection:
                        selectedPage = .reflection
                    case .timeline:
                        selectedPage = .timeline
                    }
                case .openFreePreview:
                    showNotificationPreview = true
                }
                notificationRouting.clear()
            }
            .sheet(isPresented: $showNotificationPreview) {
                NotificationPremiumPreviewView()
            }
    }

    private func reportCrashlyticsScreen(_ screen: MainScreen) {
        let label: String
        switch screen {
        case .capture: label = "capture"
        case .timeline: label = "timeline"
        case .intentions: label = "intentions"
        case .reflection: label = "reflection"
        case .settings: label = "settings"
        case .recall: label = "recall"
        }
        CrashReportingService.shared.setLastScreen(label)
        AnalyticsService.shared.logScreen(label)
    }
}

private enum MainScreen: Hashable {
    case capture
    case timeline
    case intentions
    case reflection
    case settings
    case recall
}
