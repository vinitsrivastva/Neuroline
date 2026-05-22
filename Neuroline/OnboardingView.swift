import SwiftUI
import UIKit

// MARK: - Onboarding View
// 5-screen premium experience shown on first launch only.
// Calls onFinish when the user skips or completes the flow.

struct OnboardingView: View {
    let onFinish: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentPage = 0
    @State private var activeLegalDocument: LegalDocumentType?
    @State private var showNotificationPermission = false
    @State private var showWelcomeSetup = false
    @State private var showMemorySeedQuestionnaire = false
    @State private var showMemorySeedImport = false
    @State private var showFirstReflection = false
    @State private var firstReflectionContent: MemorySeedFirstReflectionContent?

    private let totalPages = 5

    // Subtle per-page canvas tint — keeps backgrounds cohesive, not jarring
    private var pageTint: Color {
        switch currentPage {
        case 0: return NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.05)
        case 1: return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
        case 2: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.05)
        case 3: return Color(red: 0.76, green: 0.58, blue: 0.96).opacity(0.04)
        case 4: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.03)
        default: return .clear
        }
    }

    var body: some View {
        Group {
            if showFirstReflection, let content = firstReflectionContent {
                MemorySeedFirstReflectionOnboardingView(
                    content: content,
                    onEnter: { finishOnboarding(withSuccess: true) },
                    onCaptureNow: {
                        UserDefaults.standard.set(true, forKey: OnboardingStateStore.openCaptureOnLaunchKey)
                        finishOnboarding(withSuccess: true)
                    },
                    onEnableDailyReminder: {
                        Task {
                            let manager = NotificationManager.shared
                            manager.setDailyThoughtReminderEnabled(true)
                            await manager.scheduleDailyReminder(
                                hour: manager.dailyThoughtReminderHour,
                                minute: manager.dailyThoughtReminderMinute
                            )
                            await MainActor.run {
                                MemoryToastCenter.shared.showSuccess("Daily reminder enabled")
                            }
                        }
                    },
                    onShareApp: { shareNeuroline() }
                )
                .transition(.opacity)
            } else if showMemorySeedImport {
                MemorySeedImportOnboardingView(
                    onContinue: { finishOnboarding(withSuccess: true) },
                    onSkip: { advanceToFirstReflection() }
                )
                .transition(.opacity)
            } else if showMemorySeedQuestionnaire {
                MemorySeedQuestionnaireView(
                    onComplete: {
                        UserDefaults.standard.set(false, forKey: OnboardingStateStore.skippedMemorySeedSetupKey)
                        advanceToImportOrFinish()
                    },
                    onBackToWelcome: {
                        withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                            showMemorySeedQuestionnaire = false
                            showWelcomeSetup = true
                        }
                    }
                )
                .transition(.opacity)
            } else if showWelcomeSetup {
                WelcomeSetupOnboardingView(
                    onBegin: {
                        UserDefaults.standard.set(false, forKey: OnboardingStateStore.skippedMemorySeedSetupKey)
                        withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                            showWelcomeSetup = false
                            showMemorySeedQuestionnaire = true
                        }
                    },
                    onSkipSetup: {
                        UserDefaults.standard.set(true, forKey: OnboardingStateStore.skippedMemorySeedSetupKey)
                        finishOnboarding(withSuccess: false)
                    }
                )
                .transition(.opacity)
            } else if showNotificationPermission {
                NotificationPermissionOnboardingView {
                    withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                        showWelcomeSetup = true
                    }
                }
                .transition(.opacity)
            } else {
                onboardingPager
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .sheet(item: $activeLegalDocument) { documentType in
            LegalWebViewSheet(documentType: documentType) {
                activeLegalDocument = nil
            }
        }
    }

    private var onboardingPager: some View {
        ZStack {
            // Layer 1: fluidic canvas background
            FluidicMemoryBackground()

            // Layer 2: per-page accent tint (animated)
            pageTint
                .ignoresSafeArea()
                .animation(
                    reduceMotion ? .none : .easeInOut(duration: 0.7),
                    value: currentPage
                )

            // Layer 3: swipeable page content
            TabView(selection: $currentPage) {
                ForEach(0..<totalPages, id: \.self) { index in
                    OnboardingPageContent(
                        index: index,
                        currentPage: currentPage,
                        reduceMotion: reduceMotion
                    )
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            // Layer 4: controls overlay (never part of swipe area)
            VStack(spacing: 0) {
                // Skip — top right
                HStack {
                    Spacer()
                    Button {
                        skipOnboarding()
                    } label: {
                        Text("Skip")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(MemoryButtonStyle())
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.sm)

                Spacer()

                // Indicator + primary CTA
                VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    OnboardingPageIndicator(
                        currentPage: currentPage,
                        totalPages: totalPages
                    ) { index in
                        navigateTo(index)
                    }

                    OnboardingButton(
                        title: currentPage == totalPages - 1
                            ? "Start using Neuroline"
                            : "Continue",
                        style: .primary
                    ) {
                        handleContinue()
                    }

                    HStack(spacing: 16) {
                        Button("Privacy Policy") { activeLegalDocument = .privacyPolicy }
                        Text("·")
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.6))
                        Button("Terms of Service") { activeLegalDocument = .termsOfService }
                    }
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
            }
        }
    }

    // MARK: - Actions

    private func handleContinue() {
        if currentPage < totalPages - 1 {
            if !reduceMotion {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                currentPage += 1
            }
        } else {
            if !reduceMotion {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                showNotificationPermission = true
            }
        }
    }

    private func navigateTo(_ index: Int) {
        withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
            currentPage = index
        }
    }

    private func skipOnboarding() {
        NotificationManager.shared.markNotificationsOnboardingSeen()
        finishOnboarding(withSuccess: false)
    }

    private func advanceToImportOrFinish() {
        let cfg = rc.config
        if cfg.featureImportEnabled && !cfg.killImportProcessing {
            withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                showMemorySeedQuestionnaire = false
                showMemorySeedImport = true
            }
        } else {
            advanceToFirstReflection()
        }
    }

    private func advanceToFirstReflection() {
        let answers = MemorySeedAnswersStore.load()
        guard !answers.isEmpty else {
            finishOnboarding(withSuccess: true)
            return
        }
        firstReflectionContent = MemorySeedFirstReflectionGenerator.generate(from: answers)
        withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
            showMemorySeedImport = false
            showMemorySeedQuestionnaire = false
            showFirstReflection = true
        }
    }

    private func shareNeuroline() {
        let message = "Neuroline — a private memory layer for your thoughts. Everything stays on your iPhone."
        let controller = UIActivityViewController(activityItems: [message], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController else {
            return
        }
        var presenter = root
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(controller, animated: true)
    }

    private func finishOnboarding(withSuccess: Bool) {
        if withSuccess && !reduceMotion {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        UserDefaults.standard.set(true, forKey: OnboardingStateStore.key)
        onFinish()
    }
}

// MARK: - Onboarding Page Content
// Each page manages its own text animation and triggers visual re-creation on revisit.

private struct OnboardingPageContent: View {
    let index: Int
    let currentPage: Int
    let reduceMotion: Bool

    @State private var showContent = false
    @State private var visualKey = UUID() // changing this forces the visual to re-create

    private static let pages: [(title: String, subtitle: String)] = [
        (
            "Your private memory layer",
            "Capture thoughts, ideas, reminders, and reflections before they disappear."
        ),
        (
            "Speak or type what's on your mind",
            "Turn fleeting thoughts into searchable memories with voice or text capture."
        ),
        (
            "Ask your memory anything",
            "Neuroline recalls related thoughts by meaning, not just exact words."
        ),
        (
            "Notice what keeps coming back",
            "Private reflections help you see patterns across your thoughts over time."
        ),
        (
            "Private by design",
            "Your memories stay on your iPhone. Voice, recall, and reflections stay private."
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(minHeight: 90) // headroom for the Skip button

            // Animated visual — keyed so re-visits replay the animation
            pageVisual
                .id(visualKey)
                .opacity(showContent ? 1 : 0)
                .scaleEffect(showContent ? 1 : 0.92)
                .animation(
                    reduceMotion
                        ? .none
                        : .spring(response: 0.6, dampingFraction: 0.82).delay(0.06),
                    value: showContent
                )

            Spacer().frame(minHeight: 20, maxHeight: 40)

            // Title + subtitle
            VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                Text(Self.pages[index].title)
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .opacity(showContent ? 1 : 0)
                    .offset(y: showContent ? 0 : 18)
                    .animation(
                        reduceMotion
                            ? .none
                            : .spring(response: 0.65, dampingFraction: 0.82).delay(0.16),
                        value: showContent
                    )

                Text(Self.pages[index].subtitle)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .opacity(showContent ? 1 : 0)
                    .offset(y: showContent ? 0 : 12)
                    .animation(
                        reduceMotion
                            ? .none
                            : .spring(response: 0.65, dampingFraction: 0.82).delay(0.24),
                        value: showContent
                    )
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xxl)

            Spacer().frame(minHeight: 180) // clearance for the indicator + button overlay
        }
        .onAppear {
            if currentPage == index {
                showContent = true
            }
        }
        .onChange(of: currentPage) { newPage in
            if newPage == index {
                // Reset then re-animate on revisit
                showContent = false
                visualKey = UUID()
                DispatchQueue.main.async {
                    withAnimation(reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.82)) {
                        showContent = true
                    }
                }
            } else {
                withAnimation(reduceMotion ? .none : .easeOut(duration: 0.18)) {
                    showContent = false
                }
            }
        }
    }

    @ViewBuilder
    private var pageVisual: some View {
        switch index {
        case 0: MemoryOrbVisual()
        case 1: VoiceCaptureVisual()
        case 2: RecallPreviewVisual()
        case 3: ReflectionPreviewVisual()
        case 4: PrivacyVisual()
        default: EmptyView()
        }
    }
}

// MARK: - Onboarding Button

enum OnboardingButtonStyle { case primary, secondary }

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
                .background(buttonBackground)
                .overlay(buttonOverlay)
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
                .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel(title)
    }

    private var textColor: Color {
        style == .primary ? .white : NeurolineMemoryOS.Colors.textSecondary
    }

    @ViewBuilder
    private var buttonBackground: some View {
        if style == .primary {
            LinearGradient(
                colors: [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            NeurolineMemoryOS.Colors.surfaceElevated
        }
    }

    @ViewBuilder
    private var buttonOverlay: some View {
        let shape = RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
        if style == .primary {
            shape.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.35), .white.opacity(0.10)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.5
            )
        } else {
            shape.strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        }
    }

    private var shadowColor: Color {
        style == .primary
            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35)
            : NeurolineMemoryOS.Elevation.card().0
    }
    private var shadowRadius: CGFloat { style == .primary ? 18 : NeurolineMemoryOS.Elevation.card().1 }
    private var shadowY: CGFloat { style == .primary ? 6 : NeurolineMemoryOS.Elevation.card().3 }
}

// MARK: - Debug Helpers

#if DEBUG
extension OnboardingView {
    static func resetOnboarding() {
        UserDefaults.standard.set(false, forKey: OnboardingStateStore.key)
        UserDefaults.standard.set(false, forKey: OnboardingStateStore.skippedMemorySeedSetupKey)
        UserDefaults.standard.set(false, forKey: NotificationOnboardingStore.notificationsOnboardingSeen)
        MemorySeedAnswersStore.clear()
        print("🔄 Onboarding reset — will show on next launch")
    }
}
#endif
