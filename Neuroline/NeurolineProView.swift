import SwiftUI

// MARK: - Plan Screen Mode

enum PlanScreenMode: Equatable {
    case onboardingChoice   // Post-onboarding: show Free + Pro, allow "Continue Free"
    case inAppUpgrade       // In-app: show current plan mini-card + Pro upgrade only
}

// MARK: - Upgrade Source (for contextual in-app copy)

enum UpgradeSource {
    case general
    case recallLimit
    case reflectionLimit
    case thoughtLimit
    case importLimit

    var eyebrow: String {
        switch self {
        case .general:          return "NEUROLINE PRO"
        case .recallLimit:      return "MEMORY RECALL"
        case .reflectionLimit:  return "REFLECTION"
        case .thoughtLimit:     return "MEMORY SPACE"
        case .importLimit:      return "IMPORT"
        }
    }

    var title: String {
        switch self {
        case .general:          return "Unlock your full memory layer"
        case .recallLimit:      return "Recall without daily limits"
        case .reflectionLimit:  return "Unlock deeper reflection"
        case .thoughtLimit:     return "Keep building your memory"
        case .importLimit:      return "Bring in your old notes"
        }
    }

    func contextualSubtitle(config: AppRemoteConfig) -> String {
        let limits = PlanLimitsProvider.effectiveLimits(from: config)
        switch self {
        case .general:
            return "Upgrade to recall more, reflect deeper, and keep building without limits."
        case .recallLimit:
            let r = limits.recallPerDay
            if r <= 0 {
                return "Free Starter recall is limited. Pro gives unlimited recall from your private memory layer."
            }
            let daily = r == 1 ? "1 memory recall per day" : "\(r) memory recalls per day"
            return "Free Starter includes \(daily). Pro gives unlimited recall from your private memory layer."
        case .reflectionLimit:
            let w = limits.reflectionRefreshesPerWeek
            if w <= 0 {
                return "Unlock longer-term patterns, connected threads, and unlimited reflection refreshes."
            }
            let weekly = w == 1 ? "1 reflection refresh per week" : "\(w) reflection refreshes per week"
            return "Free Starter includes \(weekly). Pro unlocks deeper reflection and unlimited refreshes."
        case .thoughtLimit:
            let maxT = limits.maxThoughts
            if maxT <= 0 {
                return "Keep building your private memory with Pro."
            }
            return "Free Starter is limited to \(maxT) thoughts. Pro gives you unlimited capture."
        case .importLimit:
            return "Pro lets you import old notes and build a richer memory timeline."
        }
    }
}

// MARK: - Neuroline Pro View

struct NeurolineProView: View {

    // MARK: - Configuration

    var onContinueFree: (() -> Void)? = nil
    var onDismiss: (() -> Void)? = nil
    var mode: PlanScreenMode = .onboardingChoice
    var upgradeSource: UpgradeSource = .general

    // MARK: - State

    @StateObject private var vm = SubscriptionViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var remoteConfig = RemoteConfigService.shared
    @AppStorage("neuroline.isPro") private var isPro = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var appeared = false
    @State private var proGlowOpacity: Double = 0.45
    @State private var onboardingSelection: OnboardingPlanSelection = .pro
    @State private var activeLegalDocument: LegalDocumentType?
    @State private var upsellPreviewInsight: MemoryInsight?
    @Namespace private var billingNS

    private enum OnboardingPlanSelection { case free, pro }

    // MARK: - Body

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(spacing: 0) {
                closeRow

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        heroSection
                        mainContent
                        trustSection
                        Spacer(minLength: 180)
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomCTASection }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            vm.loadProductsAndCustomerInfo()
            if mode == .inAppUpgrade {
                Task { upsellPreviewInsight = await ProUpsellPreviewProvider.loadPreviewInsight() }
            }

            if mode == .onboardingChoice, !remoteConfig.config.freeStarterEnabled {
                onboardingSelection = .pro
            }
            if !remoteConfig.config.showYearlyPlan, vm.selectedBilling == .yearly {
                vm.selectedBilling = .weekly
            }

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
        .onChange(of: vm.hasProEntitlement) { _, hasPro in
            guard hasPro else { return }
            (onDismiss ?? { dismiss() })()
        }
        .sheet(isPresented: $vm.showRevenueCatPaywall) {
            RevenueCatPaywallContainer {
                Task { await vm.refreshCustomerInfo() }
            }
        }
        .sheet(item: $activeLegalDocument) { documentType in
            LegalWebViewSheet(documentType: documentType) {
                activeLegalDocument = nil
            }
        }
    }

    // MARK: - Close Row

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
                    .overlay(Circle().strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1))
            }
            .buttonStyle(MemoryButtonStyle())
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.md)
    }

    // MARK: - Hero Section

    @ViewBuilder
    private var heroSection: some View {
        if mode == .onboardingChoice {
            onboardingHero
        } else {
            upgradeHero
        }
    }

    private var onboardingHero: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.28),
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12),
                                .clear
                            ],
                            center: .center, startRadius: 0, endRadius: 44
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
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)

                    Ellipse()
                        .fill(LinearGradient(colors: [.white.opacity(0.36), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 28, height: 18)
                        .offset(x: -8, y: -8)
                        .blendMode(.plusLighter)

                    Image(systemName: "sparkles")
                        .font(.neurolineRounded(22, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5), radius: 18)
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
        .animation(reduceMotion ? .none : .spring(response: 0.68, dampingFraction: 0.84), value: appeared)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Choose your memory space. Start free, upgrade when Neuroline becomes part of how you think.")
    }

    @ViewBuilder
    private var upgradeHero: some View {
        if let insight = upsellPreviewInsight {
            ProUpsellHeroSection(
                insight: insight,
                appeared: appeared,
                reduceMotion: reduceMotion
            )
        } else {
            upgradeHeroPlaceholder
        }
    }

    private var upgradeHeroPlaceholder: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated)
                .frame(height: 160)
                .overlay {
                    ProgressView()
                        .tint(NeurolineMemoryOS.Colors.neuralViolet)
                }

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("See patterns across 3+ months")
                Text("Unlimited reflections, refreshed daily")
                Text("Ask your memory anything, anytime")
            }
            .font(NeurolineMemoryOS.Typography.body())
            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, NeurolineMemoryOS.Spacing.md)
        .padding(.bottom, NeurolineMemoryOS.Spacing.lg)
        .opacity(appeared ? 1 : 0)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.3), value: appeared)
    }

    // MARK: - Main Content (mode-branching)

    @ViewBuilder
    private var mainContent: some View {
        if mode == .inAppUpgrade {
            currentPlanMiniCard
                .padding(.bottom, NeurolineMemoryOS.Spacing.md)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.66, dampingFraction: 0.84).delay(0.08),
                    value: appeared
                )
        }

        proCardSection

        if mode == .onboardingChoice, remoteConfig.config.freeStarterEnabled {
            freeStarterCard
                .padding(.top, NeurolineMemoryOS.Spacing.md)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 14)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.66, dampingFraction: 0.84).delay(0.18),
                    value: appeared
                )
        }
    }

    // MARK: - Current Plan Mini-Card (inAppUpgrade only)

    private var currentPlanMiniCard: some View {
        let hasPro = isPro || vm.hasProEntitlement
        return HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.surfaceTinted)
                    .frame(width: 38, height: 38)
                Image(systemName: hasPro ? "crown.fill" : "person.fill")
                    .font(.neurolineRounded(14, weight: .medium))
                    .foregroundStyle(hasPro ? NeurolineMemoryOS.Colors.neuralViolet : NeurolineMemoryOS.Colors.textTertiary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("CURRENT PLAN")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .kerning(0.7)
                Text(hasPro ? "Neuroline Pro" : "Free Starter")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Text(hasPro ? "Unlimited recall and full memory timeline unlocked." : "Daily recall and weekly reflection limits apply.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.55))
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hasPro ? "Current plan: Neuroline Pro. Unlimited recall and full memory timeline unlocked." : "Current plan: Free Starter. Daily recall and weekly reflection limits apply.")
    }

    // MARK: - Pro Card

    private var proCardSection: some View {
        let proIsSelected = mode == .onboardingChoice && onboardingSelection == .pro
        let activeBorderOpacity = mode == .inAppUpgrade ? proGlowOpacity : (proIsSelected ? proGlowOpacity : proGlowOpacity * 0.45)

        return VStack(spacing: 0) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedSubscriptionTitle)
                        .font(NeurolineMemoryOS.Typography.sectionTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? .none : .easeInOut(duration: 0.22), value: vm.selectedBilling)
                    Text(mode == .inAppUpgrade
                         ? "Unlimited recall, deeper reflection, and your full private memory timeline."
                         : "Your full private AI memory layer.")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                recommendedBadge
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
            .padding(.top, NeurolineMemoryOS.Spacing.xl)
            .padding(.bottom, NeurolineMemoryOS.Spacing.lg)

            proCardDivider

            billingToggle
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.lg)

            priceDisplay
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.top, NeurolineMemoryOS.Spacing.md)
                .padding(.bottom, NeurolineMemoryOS.Spacing.lg)

            proCardDivider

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
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(activeBorderOpacity),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(activeBorderOpacity * 0.62)
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(proIsSelected || mode == .inAppUpgrade ? 0.16 : 0.08), radius: 24, x: 0, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .onTapGesture {
            if mode == .onboardingChoice {
                withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.75)) {
                    onboardingSelection = .pro
                }
            }
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 18)
        .animation(
            reduceMotion ? .none : .spring(response: 0.66, dampingFraction: 0.84).delay(mode == .inAppUpgrade ? 0.14 : 0.10),
            value: appeared
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(selectedSubscriptionTitle). \(priceValueForSelectedBilling)\(priceUnitForSelectedBilling). Recommended.")
        .accessibilityAddTraits(mode == .onboardingChoice && proIsSelected ? [.isSelected] : [])
    }

    private var recommendedBadge: some View {
        Text("Recommended")
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                LinearGradient(
                    colors: [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue.opacity(0.9)],
                    startPoint: .leading, endPoint: .trailing
                )
            )
            .clipShape(Capsule())
    }

    private var proCardDivider: some View {
        Rectangle().fill(NeurolineMemoryOS.Colors.border).frame(height: 1)
    }

    // MARK: - Billing Toggle

    private var visibleBillingOptions: [SubscriptionViewModel.BillingOption] {
        remoteConfig.config.showYearlyPlan
            ? [.weekly, .monthly, .yearly]
            : [.weekly, .monthly]
    }

    private var billingToggle: some View {
        HStack(spacing: 0) {
            ForEach(visibleBillingOptions) { option in
                let isSelected = vm.selectedBilling == option
                Button {
                    if !reduceMotion { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                    withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.72)) {
                        vm.selectedBilling = option
                    }
                } label: {
                    ZStack {
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue.opacity(0.88)],
                                        startPoint: .leading, endPoint: .trailing
                                    )
                                )
                                .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28), radius: 8, x: 0, y: 3)
                                .matchedGeometryEffect(id: "billing-selection", in: billingNS)
                        }

                        HStack(spacing: 5) {
                            Text(option.rawValue)
                                .font(NeurolineMemoryOS.Typography.bodyMedium())
                                .foregroundStyle(isSelected ? .white : NeurolineMemoryOS.Colors.textSecondary)

                            if let intro = vm.introOffer(for: option) {
                                billingCapsule(intro.shortBadge, isSelected: isSelected)
                            } else if option == .yearly, let savings = vm.yearlySavingsLabel {
                                billingCapsule(savings, isSelected: isSelected)
                            }
                        }
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(MemoryButtonStyle())
                .accessibilityLabel(billingAccessibilityLabel(for: option))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(NeurolineMemoryOS.Colors.canvas.opacity(0.5))
                .overlay(Capsule().strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1))
        )
    }

    private func billingCapsule(_ text: String, isSelected: Bool) -> some View {
        Text(text)
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(isSelected ? .white.opacity(0.9) : NeurolineMemoryOS.Colors.neuralViolet)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(
                    isSelected
                        ? Color.white.opacity(0.22)
                        : NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10)
                )
            )
            .transition(.opacity.combined(with: .scale(scale: 0.88)))
    }

    private func billingAccessibilityLabel(for option: SubscriptionViewModel.BillingOption) -> String {
        if let intro = vm.introOffer(for: option) {
            return "\(option.rawValue), \(intro.headline)"
        }
        if option == .yearly, let savings = vm.yearlySavingsLabel {
            return "\(option.rawValue), \(savings)"
        }
        return option.rawValue
    }

    // MARK: - Price Display

    private var priceDisplay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(priceValueForSelectedBilling)
                    .font(.custom("Manrope-Bold", size: 44))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .contentTransition(.opacity)
                Text(priceUnitForSelectedBilling)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .contentTransition(.opacity)
            }

            if vm.selectedBilling == .yearly, vm.selectedIntroOffer == nil, let note = vm.yearlyPerMonthNote {
                Text(note)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let intro = vm.selectedIntroOffer {
                VStack(alignment: .leading, spacing: 3) {
                    Text(intro.headline)
                        .font(NeurolineMemoryOS.Typography.cardTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    Text(intro.detail)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if vm.selectedBilling == .yearly, let note = vm.yearlyPerMonthNote {
                        Text(note)
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.22), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(intro.headline). \(intro.detail)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.22), value: vm.selectedBilling)
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.22), value: vm.selectedIntroOffer)
    }

    // MARK: - Pro Feature Row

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
        .accessibilityLabel(feature.detail != nil ? "\(feature.title). \(feature.detail!)" : feature.title)
    }

    // MARK: - Free Starter Card (onboardingChoice only)

    private var freeStarterCard: some View {
        let freeIsSelected = onboardingSelection == .free

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Free Starter")
                            .font(NeurolineMemoryOS.Typography.cardTitle())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        if freeIsSelected {
                            Text("Selected")
                                .font(NeurolineMemoryOS.Typography.micro())
                                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.09))
                                .clipShape(Capsule())
                                .transition(.opacity.combined(with: .scale(scale: 0.85)))
                        }
                    }
                    .animation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.75), value: freeIsSelected)

                    Text("Start building your private memory space.")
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

            Rectangle().fill(NeurolineMemoryOS.Colors.borderSubtle).frame(height: 1)

            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible())],
                spacing: NeurolineMemoryOS.Spacing.sm
            ) {
                ForEach(PlanLimitsProvider.starterMarketingLines(config: remoteConfig.config), id: \.self) { line in
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.neurolineRounded(9, weight: .bold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                        Text(line)
                            .font(.neurolineRounded(11.5, weight: .medium))
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(line)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
        }
        .background(freeIsSelected ? NeurolineMemoryOS.Colors.surfaceElevated : NeurolineMemoryOS.Colors.surface)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(
                    freeIsSelected
                        ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35)
                        : NeurolineMemoryOS.Colors.border,
                    lineWidth: freeIsSelected ? 1.5 : 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .animation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.75), value: freeIsSelected)
        .contentShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .onTapGesture {
            if !reduceMotion { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.75)) {
                onboardingSelection = .free
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Free Starter plan, $0 per month.")
        .accessibilityAddTraits(freeIsSelected ? [.isSelected] : [])
        .accessibilityHint("Tap to select Free Starter")
    }

    // MARK: - Trust Section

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
                    .fixedSize(horizontal: false, vertical: true)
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
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.4).delay(0.28), value: appeared)
    }

    // MARK: - Bottom CTA

    private var bottomCTASection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            if let info = vm.infoMessage {
                Text(info)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    .multilineTextAlignment(.center)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .animation(.easeOut(duration: 0.22), value: vm.infoMessage)
            } else if let error = vm.errorMessage {
                Text(error)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(Color(red: 0.9, green: 0.3, blue: 0.3))
                    .multilineTextAlignment(.center)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .animation(.easeOut(duration: 0.22), value: vm.errorMessage)
            }

            // Primary CTA
            Button {
                handleCTATap()
            } label: {
                ZStack {
                    if vm.isPurchasing {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Text(ctaTitle)
                            .font(NeurolineMemoryOS.Typography.sectionTitle())
                            .foregroundStyle(.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(ctaBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.32), .white.opacity(0.10)],
                                startPoint: .top, endPoint: .bottom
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
            .accessibilityLabel(ctaTitle)
            .accessibilityHint(ctaAccessibilityHint)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.18), value: onboardingSelection)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.18), value: vm.selectedBilling)

            // Secondary row
            secondaryRow

            HStack(spacing: 16) {
                Button("Privacy Policy") { activeLegalDocument = .privacyPolicy }
                Text("·")
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.5))
                Button("Terms of Service") { activeLegalDocument = .termsOfService }
            }
            .font(NeurolineMemoryOS.Typography.caption())
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .buttonStyle(.plain)

            Text(renewalDisclosure)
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

    @ViewBuilder
    private var secondaryRow: some View {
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

            // Show "Continue Free" only in onboardingChoice when Pro is selected
            if mode == .onboardingChoice && onboardingSelection == .pro {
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
        }
        .animation(reduceMotion ? .none : .easeInOut(duration: 0.18), value: onboardingSelection)
    }

    // MARK: - CTA Helpers

    private var ctaTitle: String {
        if vm.isPurchasing { return "Setting up…" }
        if mode == .onboardingChoice, onboardingSelection == .free { return "Continue Free" }
        switch vm.selectedBilling {
        case .weekly: return "Start Weekly Plan"
        case .monthly: return "Start Monthly Plan"
        case .yearly: return "Start Yearly Plan"
        }
    }

    private var ctaBackground: some View {
        Group {
            if mode == .onboardingChoice && onboardingSelection == .free {
                // Muted gradient for Continue Free CTA
                LinearGradient(
                    colors: [
                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.55),
                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.45)
                    ],
                    startPoint: .leading, endPoint: .trailing
                )
            } else {
                LinearGradient(
                    colors: [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue],
                    startPoint: .leading, endPoint: .trailing
                )
            }
        }
    }

    private var ctaAccessibilityHint: String {
        if mode == .onboardingChoice, onboardingSelection == .free {
            return "Starts with the Free Starter plan"
        }
        if let intro = vm.selectedIntroOffer {
            return "Starts \(selectedSubscriptionTitle) at \(vm.currentDisplayPrice). \(intro.headline). \(intro.detail)"
        }
        return "Starts \(selectedSubscriptionTitle) at \(vm.currentDisplayPrice)"
    }

    private var selectedSubscriptionTitle: String {
        switch vm.selectedBilling {
        case .weekly: return "Neuroline Pro Weekly"
        case .monthly: return "Neuroline Pro Monthly"
        case .yearly: return "Neuroline Pro Yearly"
        }
    }

    private var priceValueForSelectedBilling: String {
        switch vm.selectedBilling {
        case .weekly: return vm.weeklyPrice
        case .monthly: return vm.monthlyPrice
        case .yearly: return vm.yearlyPrice
        }
    }

    private var priceUnitForSelectedBilling: String {
        switch vm.selectedBilling {
        case .weekly: return "/ week"
        case .monthly: return "/ month"
        case .yearly: return "/ year"
        }
    }

    private var renewalDisclosure: String {
        if let intro = vm.selectedIntroOffer {
            return "\(intro.headline.capitalized). \(intro.detail). Subscriptions renew automatically unless cancelled. Manage or cancel anytime in App Store settings."
        }
        return "Subscriptions renew automatically unless cancelled. Manage or cancel anytime in App Store settings."
    }

    private func handleCTATap() {
        if !reduceMotion { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        switch mode {
        case .onboardingChoice:
            if onboardingSelection == .free {
                (onContinueFree ?? { dismiss() })()
            } else {
                vm.purchase()
            }
        case .inAppUpgrade:
            vm.purchase()
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Onboarding Choice — Light") {
    NeurolineProView(
        onContinueFree: {},
        onDismiss: {},
        mode: .onboardingChoice
    )
    .preferredColorScheme(.light)
}

#Preview("In-App Upgrade — Recall Limit") {
    NeurolineProView(
        onDismiss: {},
        mode: .inAppUpgrade,
        upgradeSource: .recallLimit
    )
    .preferredColorScheme(.light)
}

#Preview("In-App Upgrade — Dark") {
    NeurolineProView(
        onDismiss: {},
        mode: .inAppUpgrade,
        upgradeSource: .general
    )
    .preferredColorScheme(.dark)
}
#endif
