import SwiftUI

/// Post-notification welcome step — explains memory seeding before plan selection / paywall.
struct WelcomeSetupOnboardingView: View {
    let onBegin: () -> Void
    let onSkipSetup: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showContent = false
    @State private var visualKey = UUID()

    private let nextSteps: [(number: String, text: String)] = [
        ("1", "Answer 5 quick questions"),
        ("2", "Import from your existing notes (optional)"),
        ("3", "See your first reflection — immediately")
    ]

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    Spacer().frame(minHeight: 48)

                    WelcomeSetupOrbVisual()
                        .id(visualKey)
                        .opacity(showContent ? 1 : 0)
                        .scaleEffect(showContent ? 1 : 0.92)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.6, dampingFraction: 0.82).delay(0.06),
                            value: showContent
                        )

                    Spacer().frame(minHeight: 20, maxHeight: 32)

                    VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                        Text("Welcome to Neuroline")
                            .font(NeurolineMemoryOS.Typography.micro())
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                            .textCase(.uppercase)
                            .kerning(1.4)
                            .opacity(showContent ? 1 : 0)
                            .offset(y: showContent ? 0 : 10)
                            .animation(
                                reduceMotion
                                    ? .none
                                    : .spring(response: 0.65, dampingFraction: 0.82).delay(0.12),
                                value: showContent
                            )

                        Text("Your mind, finally organized.")
                            .font(NeurolineMemoryOS.Typography.screenTitle())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(2)
                            .minimumScaleFactor(0.8)
                            .opacity(showContent ? 1 : 0)
                            .offset(y: showContent ? 0 : 14)
                            .animation(
                                reduceMotion
                                    ? .none
                                    : .spring(response: 0.65, dampingFraction: 0.82).delay(0.18),
                                value: showContent
                            )

                        Text("We'll take 2 minutes to seed your memory so Neuroline works from day one — not week four.")
                            .font(NeurolineMemoryOS.Typography.body())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                            .opacity(showContent ? 1 : 0)
                            .offset(y: showContent ? 0 : 10)
                            .animation(
                                reduceMotion
                                    ? .none
                                    : .spring(response: 0.65, dampingFraction: 0.82).delay(0.24),
                                value: showContent
                            )
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xxl)

                    Spacer().frame(minHeight: 24, maxHeight: 32)

                    whatHappensNextCard
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 16)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.65, dampingFraction: 0.82).delay(0.30),
                            value: showContent
                        )

                    Spacer().frame(minHeight: 28)
                }
            }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    OnboardingButton(title: "Begin →", style: .primary) {
                        if !reduceMotion {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        onBegin()
                    }

                    Button(action: onSkipSetup) {
                        Text("Skip setup, explore first")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            .underline()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Skip setup and explore first")
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
                .opacity(showContent ? 1 : 0)
                .offset(y: showContent ? 0 : 12)
                .animation(
                    reduceMotion
                        ? .none
                        : .spring(response: 0.65, dampingFraction: 0.82).delay(0.36),
                    value: showContent
                )
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            visualKey = UUID()
            withAnimation(reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.82)) {
                showContent = true
            }
        }
    }

    private var whatHappensNextCard: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            Text("What happens next")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                .textCase(.uppercase)
                .kerning(1.2)

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                ForEach(nextSteps, id: \.number) { step in
                    nextStepRow(number: step.number, text: step.text)
                }
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: NeurolineMemoryOS.Elevation.card().2,
            y: NeurolineMemoryOS.Elevation.card().3
        )
    }

    private func nextStepRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
            Text(number)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .strokeBorder(
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                            lineWidth: 1
                        )
                )

            Text(text)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
