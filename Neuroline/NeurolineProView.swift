import SwiftUI

// MARK: - Neuroline Pro — Pricing & Subscription Screen
// Full-screen immersive paywall using the Neuroline Memory OS design language.
// Present as a .sheet from anywhere — integrates with existing app architecture.

struct NeurolineProView: View {

    // MARK: - Configuration

    /// Called when the user taps "Continue Free" or dismisses without purchasing.
    var onContinueFree: (() -> Void)? = nil
    /// Called on a successful dismiss (can be the same as onContinueFree).
    var onDismiss: (() -> Void)? = nil

    // MARK: - State

    @StateObject private var vm = SubscriptionViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var appeared = false
    @State private var proGlowOpacity: Double = 0.45
    @Namespace private var billingNS

    // MARK: - Body

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(spacing: 0) {
                // Close row — outside scroll so it never moves
                closeRow

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        heroSection
                        proCardSection
                        freeCardSection
                        trustSection
                        Spacer(minLength: 160) // clearance for sticky CTA
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomCTASection }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            vm.onPurchaseMonthly = nil // wire to StoreKit / RevenueCat here
            vm.onPurchaseYearly  = nil

            DispatchQueue.main.async {
                withAnimation(reduceMotion ? .none : .spring(response: 0.72, dampingFraction: 0.86)) {
                    appeared = true
                }
            }
            guard !reduceMotion else { proGlowOpacity = 0.6; return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                proGlowOpacity = 0.78
            }
        }
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Close Row
    // ─────────────────────────────────────────────────────────────

    private var closeRow: some View {
        HStack {
            Spacer()
            Button {
                (onDismiss ?? { dismiss() })()
            } label: {
                Image(systemName: "xmark")
                    .font(.neurolineRounded(13, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .frame(width: 32, height: 32)
                    .background(NeurolineMemoryOS.Colors.surfaceElevated)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                    )
            }
            .buttonStyle(MemoryButtonStyle())
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.md)
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Hero Section
    // ─────────────────────────────────────────────────────────────

    private var heroSection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            // Memory spark icon
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.28),
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 44
                        )
                    )
                    .frame(width: 88, height: 88)
                    .blur(radius: 14)

                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet,
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.82)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)

                    // Pearl specular
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.36), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 18)
                        .offset(x: -8, y: -8)
                        .blendMode(.plusLighter)

                    Image(systemName: "sparkles")
                        .font(.neurolineRounded(22, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .shadow(
                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5),
                    radius: 18
                )
            }
            .padding(.top, NeurolineMemoryOS.Spacing.sm)

            Text("MEMORY LAYER")
                .font(.neurolineRounded(11, weight: .semibold))
                .kerning(1.5)
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.82))

            Text("Choose your memory space")
                .font(.custom("Manrope-Bold", size: 26))
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .multilineTextAlignment(.center)

            Text("Start free. Upgrade when Neuroline\nbecomes part of how you think.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 22)
        .animation(
            reduceMotion ? .none : .spring(response: 0.68, dampingFraction: 0.84),
            value: appeared
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Choose your memory space. Start free, upgrade when Neuroline becomes part of how you think.")
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Pro Card
    // ─────────────────────────────────────────────────────────────

    private var proCardSection: some View {
        VStack(spacing: 0) {
            // Plan header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Neuroline Pro")
                        .font(NeurolineMemoryOS.Typography.sectionTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text("Your full private AI memory layer.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
                Spacer()
                recommendedBadge
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
            .padding(.top, NeurolineMemoryOS.Spacing.xl)
            .padding(.bottom, NeurolineMemoryOS.Spacing.lg)

            proCardDivider

            // Billing toggle
            billingToggle
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.lg)

            // Price display
            priceDisplay
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.md)
                .padding(.bottom, NeurolineMemoryOS.Spacing.lg)

            proCardDivider

            // Feature list
            VStack(spacing: 0) {
                ForEach(Array(ProFeature.allCases.enumerated()), id: \.offset) { i, feature in
                    proFeatureRow(feature)

                    if i < ProFeature.allCases.count - 1 {
                        Rectangle()
                            .fill(NeurolineMemoryOS.Colors.borderSubtle)
                            .frame(height: 1)
                            .padding(.leading, 54)
                    }
                }
            }
            .padding(.bottom, NeurolineMemoryOS.Spacing.lg)
        }
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(proGlowOpacity),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(proGlowOpacity * 0.62)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.16),
            radius: 24, x: 0, y: 8
        )
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 18)
        .animation(
            reduceMotion ? .none : .spring(response: 0.66, dampingFraction: 0.84).delay(0.1),
            value: appeared
        )
    }

    private var recommendedBadge: some View {
        Text("Recommended")
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                LinearGradient(
                    colors: [
                        NeurolineMemoryOS.Colors.neuralViolet,
                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.9)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(Capsule())
    }

    private var proCardDivider: some View {
        Rectangle()
            .fill(NeurolineMemoryOS.Colors.border)
            .frame(height: 1)
    }

    // MARK: Billing Toggle

    private var billingToggle: some View {
        HStack(spacing: 0) {
            ForEach(SubscriptionViewModel.BillingOption.allCases) { option in
                let isSelected = vm.selectedBilling == option

                Button {
                    if !reduceMotion {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.72)) {
                        vm.selectedBilling = option
                    }
                } label: {
                    ZStack {
                        // Sliding selection capsule
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            NeurolineMemoryOS.Colors.neuralViolet,
                                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.88)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .shadow(
                                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28),
                                    radius: 8, x: 0, y: 3
                                )
                                .matchedGeometryEffect(id: "billing-selection", in: billingNS)
                        }

                        HStack(spacing: 5) {
                            Text(option.rawValue)
                                .font(NeurolineMemoryOS.Typography.bodyMedium())
                                .foregroundStyle(
                                    isSelected
                                        ? .white
                                        : NeurolineMemoryOS.Colors.textSecondary
                                )

                            // Savings badge on the Yearly option
                            if option == .yearly, let savings = vm.yearlySavingsLabel {
                                Text(savings)
                                    .font(NeurolineMemoryOS.Typography.micro())
                                    .foregroundStyle(
                                        isSelected
                                            ? .white.opacity(0.9)
                                            : NeurolineMemoryOS.Colors.neuralViolet
                                    )
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule()
                                            .fill(
                                                isSelected
                                                    ? Color.white.opacity(0.22)
                                                    : NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10)
                                            )
                                    )
                                    .transition(.opacity.combined(with: .scale(scale: 0.88)))
                            }
                        }
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(MemoryButtonStyle())
                .accessibilityLabel(
                    option == .yearly && vm.yearlySavingsLabel != nil
                        ? "\(option.rawValue), \(vm.yearlySavingsLabel!)"
                        : option.rawValue
                )
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(NeurolineMemoryOS.Colors.canvas.opacity(0.5))
                .overlay(
                    Capsule()
                        .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                )
        )
    }

    // MARK: Price Display

    private var priceDisplay: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(vm.selectedBilling == .monthly ? vm.monthlyPrice : vm.yearlyPrice)
                    .font(.custom("Manrope-Bold", size: 44))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .contentTransition(.opacity)

                Text(vm.selectedBilling == .monthly ? "/ month" : "/ year")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .contentTransition(.opacity)
            }
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.22), value: vm.selectedBilling)

            if vm.selectedBilling == .yearly, let note = vm.yearlyPerMonthNote {
                Text(note)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.22), value: vm.selectedBilling)
    }

    // MARK: Pro Feature Row

    private func proFeatureRow(_ feature: ProFeature) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
                    .frame(width: 32, height: 32)
                Image(systemName: feature.icon)
                    .font(.neurolineRounded(13, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(feature.title)
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                if let detail = feature.detail {
                    Text(detail)
                        .font(.neurolineRounded(11.5, weight: .regular))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
            }

            Spacer()
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            feature.detail != nil
                ? "\(feature.title). \(feature.detail!)"
                : feature.title
        )
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Free Card
    // ─────────────────────────────────────────────────────────────

    private var freeCardSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Free")
                        .font(NeurolineMemoryOS.Typography.cardTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text("Start your private thinking space.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("$0")
                        .font(.custom("Manrope-SemiBold", size: 22))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    Text("/ month")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)

            Rectangle()
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(height: 1)

            // Free features — 2-column grid
            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible())],
                spacing: NeurolineMemoryOS.Spacing.sm
            ) {
                ForEach(FreeFeature.allCases, id: \.self) { feature in
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.neurolineRounded(9, weight: .bold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                        Text(feature.rawValue)
                            .font(.neurolineRounded(11.5, weight: .medium))
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(feature.rawValue)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
        }
        .background(NeurolineMemoryOS.Colors.surface)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .padding(.top, NeurolineMemoryOS.Spacing.md)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 14)
        .animation(
            reduceMotion ? .none : .spring(response: 0.66, dampingFraction: 0.84).delay(0.18),
            value: appeared
        )
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Trust Section
    // ─────────────────────────────────────────────────────────────

    private var trustSection: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.neurolineRounded(20, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)

            VStack(alignment: .leading, spacing: 2) {
                Text("Private by design")
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("Your thoughts stay on your iPhone. Export or delete your data anytime — free or Pro.")
                    .font(.neurolineRounded(11.5, weight: .regular))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .lineSpacing(2)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.6))
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .padding(.top, NeurolineMemoryOS.Spacing.xl)
        .opacity(appeared ? 1 : 0)
        .animation(
            reduceMotion ? .none : .easeInOut(duration: 0.4).delay(0.28),
            value: appeared
        )
    }

    // ─────────────────────────────────────────────────────────────
    // MARK: Bottom CTA (sticky via safeAreaInset)
    // ─────────────────────────────────────────────────────────────

    private var bottomCTASection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {

            // Error banner
            if let error = vm.errorMessage {
                Text(error)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(Color(red: 0.9, green: 0.3, blue: 0.3))
                    .multilineTextAlignment(.center)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .animation(.easeOut(duration: 0.22), value: vm.errorMessage)
            }

            // Primary purchase button
            Button {
                if !reduceMotion {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                vm.purchase()
            } label: {
                ZStack {
                    if vm.isPurchasing {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Text(vm.primaryCTATitle)
                            .font(NeurolineMemoryOS.Typography.sectionTitle())
                            .foregroundStyle(.white)
                    }
                }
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
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.32), .white.opacity(0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.5
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
                .shadow(
                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.38),
                    radius: 18, x: 0, y: 6
                )
                .opacity(vm.isBusy ? 0.7 : 1.0)
            }
            .disabled(vm.isBusy)
            .buttonStyle(MemoryButtonStyle())
            .accessibilityLabel(vm.primaryCTATitle)
            .accessibilityHint(
                vm.selectedBilling == .monthly
                    ? "Starts monthly subscription at \(vm.monthlyPrice) per month"
                    : "Starts yearly subscription at \(vm.yearlyPrice) per year"
            )

            // Secondary row: Restore · Continue Free
            HStack(spacing: 20) {
                Button {
                    vm.restore()
                } label: {
                    Text(vm.isRestoring ? "Restoring…" : "Restore Purchases")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                .disabled(vm.isBusy)
                .buttonStyle(.plain)
                .accessibilityLabel("Restore previous purchases")

                Text("·")
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.5))

                Button {
                    (onContinueFree ?? { dismiss() })()
                } label: {
                    Text("Continue Free")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Continue with the free plan")
            }

            // Legal footer
            Text("Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in App Store settings.")
                .font(.neurolineRounded(9.5, weight: .regular))
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.6))
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.lg)
        .padding(.bottom, NeurolineMemoryOS.Spacing.xl)
        .background(
            NeurolineMemoryOS.Colors.canvas.opacity(0.96)
                .background(.thinMaterial)
                .overlay(
                    Rectangle()
                        .fill(NeurolineMemoryOS.Colors.border.opacity(0.4))
                        .frame(height: 1),
                    alignment: .top
                )
        )
        .ignoresSafeArea(edges: .bottom)
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Pro — Light") {
    NeurolineProView()
        .preferredColorScheme(.light)
}

#Preview("Pro — Dark") {
    NeurolineProView()
        .preferredColorScheme(.dark)
}
#endif
