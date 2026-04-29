import SwiftUI

struct NeurolineMobileAppView: View {
    @State private var selectedPage = 0
    @State private var isPrivacyPresented = false

    var body: some View {
        ZStack {
            NeurolineTheme.Colors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TopAppHeader(
                    title: headerTitle,
                    trailingSystemImage: "gearshape.fill",
                    trailingAction: { isPrivacyPresented = true }
                )

                ZStack(alignment: .top) {
                    NeurolineTheme.Gradients.ambient
                        .frame(height: 180)
                        .allowsHitTesting(false)

                    TabView(selection: $selectedPage) {
                        VoiceCaptureView()
                            .tag(0)
                        MemoryTimelineView()
                            .tag(1)
                        SemanticRecallView()
                            .tag(2)
                        ReflectionView()
                            .tag(3)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.slow), value: selectedPage)
                }
                .background(NeurolineTheme.Colors.screenSurface)
            }

            if selectedPage != 0 {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        QuickCaptureButton {
                            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                                selectedPage = 0
                            }
                        }
                    }
                    .padding(.trailing, NeurolineTheme.Spacing.horizontal)
                    .padding(.bottom, 54)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            PagerDotsView(count: 4, active: selectedPage) { index in
                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager)) {
                    selectedPage = index
                }
            }
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $isPrivacyPresented) {
            PrivacySettingsView()
        }
    }

    private var headerTitle: String {
        switch selectedPage {
        case 0:
            return "Voice Capture"
        case 1:
            return "Memory Timeline"
        case 2:
            return "Semantic Recall"
        case 3:
            return "Reflection"
        default:
            return "Neuroline"
        }
    }
}
