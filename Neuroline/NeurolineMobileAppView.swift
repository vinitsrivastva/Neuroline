import SwiftUI

struct NeurolineMobileAppView: View {
    @State private var selectedPage: MainScreen = .capture

    var body: some View {
        let tabContainer = TabView(selection: $selectedPage) {
            Tab("Capture", systemImage: "mic.fill", value: .capture) {
                VoiceCaptureMemoryOS()
            }

            Tab("Timeline", systemImage: "timeline.selection", value: .timeline) {
                MemoryStreamView()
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

        Group {
            if #available(iOS 26.0, *) {
                tabContainer
                    .tabViewBottomAccessory {
                        if selectedPage != .capture {
                            HStack {
                                Spacer()
                                QuickCaptureButton {
                                    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                                        selectedPage = .capture
                                    }
                                }
                            }
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.md)
                        }
                    }
            } else {
                tabContainer
                    .overlay(alignment: .bottomTrailing) {
                        if selectedPage != .capture {
                            QuickCaptureButton {
                                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                                    selectedPage = .capture
                                }
                            }
                            .padding(.trailing, NeurolineMemoryOS.Spacing.lg)
                            .padding(.bottom, 70)
                        }
                    }
            }
        }
        .animation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.slow), value: selectedPage)
    }
}

private enum MainScreen: Hashable {
    case capture
    case timeline
    case reflection
    case settings
    case recall
}
