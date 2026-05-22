import SwiftUI

/// First reflection preview from memory seed answers — shown after skipping import, before paywall.
struct MemorySeedFirstReflectionOnboardingView: View {
    let content: MemorySeedFirstReflectionContent
    let onEnter: () -> Void
    let onCaptureNow: () -> Void
    let onEnableDailyReminder: () -> Void
    let onShareApp: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showContent = false
    @State private var cardVisible = false
    @State private var badgePulse = false
    @State private var ctaGlow = false

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.05)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    headerSection
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 12)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.6, dampingFraction: 0.82).delay(0.05),
                            value: showContent
                        )

                    patternCard
                        .opacity(cardVisible ? 1 : 0)
                        .scaleEffect(cardVisible ? 1 : 0.96)
                        .offset(y: cardVisible ? 0 : 16)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.65, dampingFraction: 0.82).delay(0.12),
                            value: cardVisible
                        )

                    Text("This deepens with every thought you capture.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .opacity(showContent ? 1 : 0)
                        .animation(
                            reduceMotion ? .none : .easeOut(duration: 0.4).delay(0.28),
                            value: showContent
                        )

                    Spacer().frame(minHeight: 200)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.lg)
            }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    enterButton

                    HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                        quickAction(icon: "mic.fill", label: "Capture now", action: onCaptureNow)
                        quickAction(icon: "bell.fill", label: "Daily reminder", tint: Color(red: 0.98, green: 0.78, blue: 0.32), action: onEnableDailyReminder)
                        quickAction(icon: "link", label: "Share app", action: onShareApp)
                    }
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
                .opacity(showContent ? 1 : 0)
                .offset(y: showContent ? 0 : 14)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.65, dampingFraction: 0.82).delay(0.32),
                    value: showContent
                )
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear { animateIn() }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(alignment: .center) {
                Text("Your first reflection")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                    .textCase(.uppercase)
                    .kerning(1.2)

                Spacer(minLength: NeurolineMemoryOS.Spacing.sm)

                seedsActiveBadge
            }

            Text("Generated from your answers — this is what Neuroline already sees in you.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)
        }
    }

    private var seedsActiveBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color(red: 0.35, green: 0.88, blue: 0.72))
                .frame(width: 6, height: 6)
                .shadow(color: Color(red: 0.35, green: 0.88, blue: 0.72).opacity(badgePulse ? 0.9 : 0.3), radius: badgePulse ? 6 : 2)
                .scaleEffect(badgePulse ? 1.15 : 1.0)

            Text("\(content.seedCount) seeds active")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.12))
        )
        .overlay(
            Capsule()
                .strokeBorder(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.28), lineWidth: 1)
        )
    }

    // MARK: - Pattern card

    private var patternCard: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            HStack(spacing: 6) {
                Image(systemName: "sparkle")
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                Text(content.patternLabel)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                    .textCase(.uppercase)
                    .kerning(1.0)
            }

            Text(content.title)
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(content.summary)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.7))
                    .frame(width: 3)

                Text(content.reflectQuestion)
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.9))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, NeurolineMemoryOS.Spacing.xs)

            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.neurolineRounded(10, weight: .medium))
                Text("Based on \(content.seedCount) seeds · just now")
                    .font(NeurolineMemoryOS.Typography.micro())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .padding(.top, NeurolineMemoryOS.Spacing.xs)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12),
            radius: 20,
            x: 0,
            y: 8
        )
    }

    // MARK: - Footer actions

    private var enterButton: some View {
        Button(action: onEnter) {
            HStack(spacing: 8) {
                Text("Enter Neuroline")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(14, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [
                        NeurolineMemoryOS.Colors.neuralViolet,
                        NeurolineMemoryOS.Colors.memoryBlue
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
            .shadow(
                color: NeurolineMemoryOS.Colors.neuralViolet.opacity(ctaGlow ? 0.45 : 0.28),
                radius: ctaGlow ? 22 : 14,
                x: 0,
                y: 6
            )
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel("Enter Neuroline")
    }

    private func quickAction(
        icon: String,
        label: String,
        tint: Color = NeurolineMemoryOS.Colors.textSecondary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: icon)
                    .font(.neurolineRounded(16, weight: .semibold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, NeurolineMemoryOS.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
        }
        .buttonStyle(MemoryButtonStyle())
    }

    private func animateIn() {
        showContent = false
        cardVisible = false
        badgePulse = false
        ctaGlow = false

        if reduceMotion {
            showContent = true
            cardVisible = true
            return
        }

        withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
            showContent = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.82)) {
                cardVisible = true
            }
        }
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
            badgePulse = true
        }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            ctaGlow = true
        }
    }
}
