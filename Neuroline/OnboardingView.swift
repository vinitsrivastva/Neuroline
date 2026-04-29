import SwiftUI

// MARK: - Main Onboarding View
// Premium 5-screen onboarding flow with fluidic Memory OS design

struct OnboardingView: View {
    @AppStorage(OnboardingStateStore.key) private var hasCompletedOnboarding = false
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var currentPage = 0
    @State private var titleOpacity: Double = 0
    @State private var subtitleOpacity: Double = 0
    @State private var visualOpacity: Double = 0
    
    let onFinish: () -> Void
    
    private let pages: [(title: String, subtitle: String)] = [
        (
            title: "Your private memory layer",
            subtitle: "Capture thoughts, ideas, reminders, and reflections before they disappear."
        ),
        (
            title: "Speak or type what's on your mind",
            subtitle: "Turn fleeting thoughts into searchable memories with voice or text capture."
        ),
        (
            title: "Ask your memory anything",
            subtitle: "Neuroline recalls related thoughts by meaning, not just exact words."
        ),
        (
            title: "Notice what keeps coming back",
            subtitle: "Private reflections help you see patterns across your thoughts over time."
        ),
        (
            title: "Private by design",
            subtitle: "Your memories stay on your iPhone. Voice, recall, and reflections run on device."
        )
    ]
    
    var body: some View {
        ZStack {
            // Fluidic background
            FluidicMemoryBackground()
            
            VStack(spacing: 0) {
                // Skip button (top-right)
                HStack {
                    Spacer()
                    
                    Button {
                        completeOnboarding()
                    } label: {
                        Text("Skip")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(MemoryButtonStyle())
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.xxl)
                
                Spacer(minLength: 40)
                
                // Animated visual for current page
                Group {
                    switch currentPage {
                    case 0:
                        MemoryOrbVisual()
                    case 1:
                        VoiceCaptureVisual()
                    case 2:
                        RecallPreviewVisual()
                    case 3:
                        ReflectionPreviewVisual()
                    case 4:
                        PrivacyVisual()
                    default:
                        EmptyView()
                    }
                }
                .opacity(visualOpacity)
                
                Spacer(minLength: 40)
                
                // Title and subtitle
                VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                    Text(pages[currentPage].title)
                        .font(NeurolineMemoryOS.Typography.screenTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .opacity(titleOpacity)
                    
                    Text(pages[currentPage].subtitle)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .opacity(subtitleOpacity)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xxl)
                .frame(height: 140, alignment: .top)
                
                Spacer(minLength: 24)
                
                // Premium page indicator
                OnboardingPageIndicator(
                    currentPage: currentPage,
                    totalPages: pages.count
                ) { index in
                    withAnimation(
                        reduceMotion ? .none : .spring(response: 0.5, dampingFraction: 0.8)
                    ) {
                        currentPage = index
                    }
                    animatePageChange()
                }
                .padding(.bottom, NeurolineMemoryOS.Spacing.lg)
                
                // Continue / Get Started button
                OnboardingButton(
                    title: currentPage == pages.count - 1 ? "Start using Neuroline" : "Continue",
                    style: .primary
                ) {
                    if currentPage < pages.count - 1 {
                        withAnimation(
                            reduceMotion ? .none : .spring(response: 0.5, dampingFraction: 0.8)
                        ) {
                            currentPage += 1
                        }
                        animatePageChange()
                    } else {
                        completeOnboarding()
                    }
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xl)
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            animatePageChange()
        }
        .onChange(of: currentPage) { _ in
            animatePageChange()
        }
        .gesture(
            DragGesture()
                .onEnded { gesture in
                    handleSwipe(gesture: gesture)
                }
        )
    }
    
    // MARK: - Helper Methods
    
    private func completeOnboarding() {
        hasCompletedOnboarding = true
        onFinish()
    }
    
    private func animatePageChange() {
        guard !reduceMotion else {
            titleOpacity = 1
            subtitleOpacity = 1
            visualOpacity = 1
            return
        }
        
        // Fade out
        withAnimation(.easeOut(duration: 0.2)) {
            titleOpacity = 0
            subtitleOpacity = 0
            visualOpacity = 0
        }
        
        // Fade in with stagger
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeIn(duration: 0.4)) {
                visualOpacity = 1
            }
            
            withAnimation(.easeIn(duration: 0.3).delay(0.1)) {
                titleOpacity = 1
            }
            
            withAnimation(.easeIn(duration: 0.3).delay(0.2)) {
                subtitleOpacity = 1
            }
        }
    }
    
    private func handleSwipe(gesture: DragGesture.Value) {
        let horizontalAmount = gesture.translation.width
        let verticalAmount = abs(gesture.translation.height)
        
        // Only respond to mostly horizontal swipes
        guard abs(horizontalAmount) > 50, abs(horizontalAmount) > verticalAmount else {
            return
        }
        
        if horizontalAmount < 0 {
            // Swipe left - next page
            if currentPage < pages.count - 1 {
                withAnimation(
                    reduceMotion ? .none : .spring(response: 0.5, dampingFraction: 0.8)
                ) {
                    currentPage += 1
                }
            }
        } else {
            // Swipe right - previous page
            if currentPage > 0 {
                withAnimation(
                    reduceMotion ? .none : .spring(response: 0.5, dampingFraction: 0.8)
                ) {
                    currentPage -= 1
                }
            }
        }
    }
}

// MARK: - Onboarding Button

enum OnboardingButtonStyle {
    case primary
    case secondary
}

struct OnboardingButton: View {
    let title: String
    let style: OnboardingButtonStyle
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(NeurolineMemoryOS.Typography.sectionTitle())
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(background)
                .overlay(overlay)
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
                .shadow(
                    color: shadowColor,
                    radius: shadowRadius,
                    x: 0,
                    y: shadowY
                )
        }
        .buttonStyle(MemoryButtonStyle())
    }
    
    // MARK: - Computed Properties
    
    private var textColor: Color {
        switch style {
        case .primary:
            return .white
        case .secondary:
            return NeurolineMemoryOS.Colors.textSecondary
        }
    }
    
    @ViewBuilder
    private var background: some View {
        switch style {
        case .primary:
            LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.neuralViolet,
                    NeurolineMemoryOS.Colors.memoryBlue
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        case .secondary:
            NeurolineMemoryOS.Colors.surfaceElevated
        }
    }
    
    @ViewBuilder
    private var overlay: some View {
        switch style {
        case .primary:
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.3),
                            .white.opacity(0.1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.5
                )
        case .secondary:
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        }
    }
    
    private var shadowColor: Color {
        switch style {
        case .primary:
            return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3)
        case .secondary:
            return NeurolineMemoryOS.Elevation.card().0
        }
    }
    
    private var shadowRadius: CGFloat {
        switch style {
        case .primary:
            return 16
        case .secondary:
            return NeurolineMemoryOS.Elevation.card().1
        }
    }
    
    private var shadowY: CGFloat {
        switch style {
        case .primary:
            return 6
        case .secondary:
            return NeurolineMemoryOS.Elevation.card().3
        }
    }
}

// MARK: - Debug Reset Helper

#if DEBUG
extension OnboardingView {
    static func resetOnboarding() {
        UserDefaults.standard.set(false, forKey: OnboardingStateStore.key)
        print("🔄 Onboarding reset - will show on next launch")
    }
}
#endif
