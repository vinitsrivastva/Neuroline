import SwiftUI

// MARK: - Reflection — Memory Pattern Screen

struct ReflectionMemoryOS: View {
    @StateObject private var viewModel = ReflectionViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onOpenSettings: () -> Void = {}

    @AppStorage("neuroline.isPro") private var isPro: Bool = false

    @State private var headerVisible = false
    @State private var heroVisible = false
    @State private var cardsVisible = false
    @State private var showProUpgrade = false

    // MARK: - Body

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            if !rc.config.featureReflectionEnabled {
                FeatureTemporarilyUnavailableView()
            } else {

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    // Header
                    headerSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerVisible ? 1 : 0)
                        .offset(y: headerVisible ? 0 : -10)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerVisible
                        )

                    // Eyebrow row: period + on-device + refresh
                    eyebrowRow
                        .padding(.top, NeurolineMemoryOS.Spacing.md)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerVisible ? 1 : 0)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.06),
                            value: headerVisible
                        )

                    // Hero summary card
                    if shouldShowHeroCard {
                        ReflectionHeroCard(
                            insightCount: displayInsights.count,
                            hasEnoughData: viewModel.hasEnoughData,
                            reduceMotion: reduceMotion
                        )
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(heroVisible ? 1 : 0)
                        .offset(y: heroVisible ? 0 : 8)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82).delay(0.10),
                            value: heroVisible
                        )
                    }

                    // Content
                    contentSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .padding(.bottom, 120)
                }
            }

            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            viewModel.syncReflectionRefreshQuota()
            headerVisible = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                heroVisible = true
            }
        }
        .task {
            guard rc.config.featureReflectionEnabled else { return }
            await viewModel.loadInsights()
            withAnimation(reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)) {
                cardsVisible = true
            }
        }
        .onChange(of: viewModel.isGenerating) { _, generating in
            if !generating {
                withAnimation(reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)) {
                    cardsVisible = true
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                guard rc.config.featureReflectionEnabled else { return }
                await viewModel.refreshInsights()
            }
        }
        .sheet(isPresented: $showProUpgrade) {
            NeurolineProView(
                onDismiss: { showProUpgrade = false },
                mode: .inAppUpgrade,
                upgradeSource: .reflectionLimit
            )
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reflection")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("What keeps returning across your thoughts.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            Spacer()
        }
    }

    // MARK: - Eyebrow Row

    private var eyebrowRow: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            // Timeframe pill
            HStack(spacing: 5) {
                Image(systemName: "calendar")
                    .font(.neurolineRounded(9, weight: .semibold))
                Text("THIS MONTH")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .kerning(0.8)
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(NeurolineMemoryOS.Colors.surfaceTinted)
            .clipShape(Capsule())

            OnDeviceMemoryBadge()

            Spacer()

            reflectionRefreshControl
        }
    }

    private var reflectionRefreshControl: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Button {
                Task { await viewModel.refreshInsights() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .rotationEffect(.degrees(viewModel.isGenerating ? 360 : 0))
                        .animation(
                            viewModel.isGenerating
                                ? .linear(duration: 0.85).repeatForever(autoreverses: false)
                                : .linear(duration: 0),
                            value: viewModel.isGenerating
                        )

                    Text(viewModel.isGenerating ? "Reflecting…" : "See another angle")
                        .font(NeurolineMemoryOS.Typography.caption())
                }
                .foregroundStyle(reflectionRefreshButtonEnabled ? NeurolineMemoryOS.Colors.neuralViolet : NeurolineMemoryOS.Colors.textTertiary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(reflectionRefreshButtonEnabled ? 0.09 : 0.05))
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        NeurolineMemoryOS.Colors.neuralViolet.opacity(reflectionRefreshButtonEnabled ? 0.18 : 0.10),
                        lineWidth: 1
                    )
                )
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(!reflectionRefreshButtonEnabled)
            .accessibilityLabel(
                viewModel.isGenerating
                    ? "Reflecting on your memories"
                    : "See another angle"
            )

            if !isPro {
                if let remaining = viewModel.reflectionRefreshRemainingToday, remaining > 0 {
                    Text("\(remaining) remaining today")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                } else {
                    Button {
                        showProUpgrade = true
                    } label: {
                        Text("Unlock unlimited in Pro")
                            .font(NeurolineMemoryOS.Typography.micro())
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Unlock unlimited reflection refreshes in Pro")
                }
            }
        }
    }

    private var reflectionRefreshButtonEnabled: Bool {
        !viewModel.isGenerating
            && (isPro || (viewModel.reflectionRefreshRemainingToday ?? 0) > 0)
    }

    // MARK: - Content Router

    @ViewBuilder
    private var contentSection: some View {
        if (viewModel.isLoading || viewModel.isGenerating) && viewModel.insights.isEmpty {
            ReflectionLoadingStateView()
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                .transition(.opacity)

        } else if let error = viewModel.errorMessage {
            ReflectionErrorStateView(message: error) {
                Task { await viewModel.refreshInsights() }
            }
            .padding(.top, NeurolineMemoryOS.Spacing.xl)
            .transition(.opacity)

        } else if viewModel.insights.isEmpty && !viewModel.hasEnoughData {
            ReflectionEmptyStateView(reduceMotion: reduceMotion)
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                .transition(.opacity)

        } else {
            insightCardsSection
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
        }
    }

    // MARK: - Insight Cards

    private var insightCardsSection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            ForEach(Array(displayInsights.enumerated()), id: \.element.id) { index, insight in
                ReflectionInsightCard(
                    insight: insight,
                    variant: cardVariant(for: index),
                    showBasedOnLabel: viewModel.totalCapturedThoughtCount >= 10,
                    viewModel: viewModel
                )
                .opacity(cardsVisible ? 1 : 0)
                .offset(y: cardsVisible ? 0 : 10)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.52, dampingFraction: 0.82)
                        .delay(Double(index) * 0.07),
                    value: cardsVisible
                )
                .accessibilityElement(children: .combine)
                .accessibilityLabel(accessibilityLabel(for: insight))
            }

            if !isPro && !displayInsights.isEmpty {
                ReflectionProCard(onUpgrade: { showProUpgrade = true })
                    .opacity(cardsVisible ? 1 : 0)
                    .offset(y: cardsVisible ? 0 : 10)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.52, dampingFraction: 0.82)
                            .delay(Double(displayInsights.count) * 0.07),
                        value: cardsVisible
                    )
            }
        }
    }

    // MARK: - Helpers

    private var displayInsights: [MemoryInsight] {
        deduplicated(Array(viewModel.insights.prefix(isPro ? 6 : 4)))
    }

    /// Hide hero when total thoughts < 10 and copy would be the single-pattern emerging message.
    private var shouldShowHeroCard: Bool {
        guard viewModel.totalCapturedThoughtCount < 10 else { return true }
        return displayInsights.count != 1
    }

    private func deduplicated(_ insights: [MemoryInsight]) -> [MemoryInsight] {
        var seen: [String: MemoryInsight] = [:]
        for insight in insights {
            let key = String(insight.title.lowercased().prefix(22))
            if let existing = seen[key] {
                if insight.evidenceThoughtIds.count > existing.evidenceThoughtIds.count {
                    seen[key] = insight
                }
            } else {
                seen[key] = insight
            }
        }
        return insights.filter { seen[String($0.title.lowercased().prefix(22))]?.id == $0.id }
    }

    private func cardVariant(for index: Int) -> ReflectionCardVariant {
        switch index {
        case 0: return .primary
        case 1: return .accent
        default: return .subtle
        }
    }

    private func accessibilityLabel(for insight: MemoryInsight) -> String {
        let type = labelForInsightType(insight.insightType)
        let count = insight.evidenceThoughtIds.count
        let evidenceSuffix = viewModel.totalCapturedThoughtCount >= 10
            ? " Based on \(count) thought\(count == 1 ? "" : "s")."
            : ""
        return "\(type): \(insight.title). \(insight.summary).\(evidenceSuffix)"
    }

    private func labelForInsightType(_ type: MemoryInsightType) -> String {
        switch type {
        case .topTheme:          return "Top theme"
        case .embeddingCluster:  return "Connected pattern"
        case .recurringPattern:  return "Recurring pattern"
        case .unfinishedLoop:    return "Something keeps returning"
        case .gentleReminder:    return "Gentle reminder"
        case .connectedThread:   return "A connected thread"
        }
    }
}

// MARK: - Reflection Hero Card

private struct ReflectionHeroCard: View {
    let insightCount: Int
    let hasEnoughData: Bool
    let reduceMotion: Bool

    @State private var nodeOpacities: [Double] = [0.22, 0.40, 0.18, 0.50]
    @State private var glow = false

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
            // Mini constellation
            HStack(alignment: .center, spacing: 0) {
                constellationView
                Spacer()
                OnDeviceMemoryBadge()
            }

            // Body copy
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Your memory patterns")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                Text(summaryText)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Footer
            HStack(spacing: 5) {
                Image(systemName: "lock.fill")
                    .font(.neurolineRounded(9, weight: .semibold))
                Text("Reflecting privately from your saved memories")
                    .font(NeurolineMemoryOS.Typography.micro())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.22),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
        )
        .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10), radius: 18, x: 0, y: 5)
        .onAppear {
            guard !reduceMotion else { return }
            glow = true
            let targets: [Double] = [0.55, 0.18, 0.60, 0.24]
            for i in 0..<4 {
                withAnimation(
                    .easeInOut(duration: 1.9 + Double(i) * 0.24)
                        .repeatForever(autoreverses: true)
                        .delay(Double(i) * 0.30)
                ) {
                    nodeOpacities[i] = targets[i]
                }
            }
        }
    }

    private var constellationView: some View {
        ZStack {
            // Thread lines
            Canvas { context, size in
                let pts: [CGPoint] = [
                    CGPoint(x: 8,  y: 8),
                    CGPoint(x: 34, y: 4),
                    CGPoint(x: 52, y: 16),
                    CGPoint(x: 28, y: 22)
                ]
                let pairs = [(0,1),(1,2),(2,3),(0,3)]
                for (a, b) in pairs {
                    var path = Path()
                    path.move(to: pts[a])
                    path.addLine(to: pts[b])
                    context.stroke(path, with: .color(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.18)), lineWidth: 1)
                }
            }
            .frame(width: 60, height: 30)

            // Nodes
            let positions: [(CGFloat, CGFloat)] = [(8,8),(34,4),(52,16),(28,22)]
            ForEach(Array(positions.enumerated()), id: \.offset) { i, pos in
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet)
                    .frame(width: i == 0 ? 6 : 4, height: i == 0 ? 6 : 4)
                    .offset(x: pos.0 - 22, y: pos.1 - 12)
                    .opacity(nodeOpacities[i])
            }
        }
        .frame(width: 60, height: 30)
    }

    private var summaryText: String {
        if !hasEnoughData || insightCount == 0 {
            return "Capture a few more thoughts and your patterns will begin to surface here."
        } else if insightCount == 1 {
            return "One pattern is beginning to emerge from your recent memories."
        } else {
            return "A few themes are starting to repeat across your thoughts this month."
        }
    }
}

// MARK: - Reflection Insight Card (public for back-compat)

enum ReflectionCardVariant {
    case primary
    case accent
    case subtle
}

struct ReflectionInsightCard: View {
    let insight: MemoryInsight
    let variant: ReflectionCardVariant
    var showBasedOnLabel: Bool = true
    var viewModel: ReflectionViewModel? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Type chip
            HStack(spacing: 6) {
                Image(systemName: iconForType(insight.insightType))
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(accentColor)
                Text(labelForType(insight.insightType))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(accentColor)
                    .kerning(0.8)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(accentColor.opacity(0.09))
            .clipShape(Capsule())

            // Title
            Text(insight.title)
                .font(variant == .primary
                    ? NeurolineMemoryOS.Typography.sectionTitle()
                    : NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            // Summary
            Text(insight.summary)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            // Evidence
            if showBasedOnLabel, !insight.evidenceThoughtIds.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "link.circle.fill")
                        .font(.neurolineRounded(10, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    let count = insight.evidenceThoughtIds.count
                    Text("Based on \(count) thought\(count == 1 ? "" : "s")")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                .padding(.top, 2)
            }

            if let viewModel {
                FeynmanGoDeeperSection(insight: insight, viewModel: viewModel)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(borderGradient, lineWidth: variant == .primary ? 1.5 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
    }

    // MARK: - Type Styling

    private var accentColor: Color {
        switch insight.insightType {
        case .recurringPattern:  return NeurolineMemoryOS.Colors.neuralViolet
        case .embeddingCluster:  return NeurolineMemoryOS.Colors.memoryBlue
        case .connectedThread:   return NeurolineMemoryOS.Colors.memoryBlue
        case .topTheme:          return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.75)
        case .unfinishedLoop:    return Color(red: 0.80, green: 0.55, blue: 0.25)
        case .gentleReminder:    return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.80)
        }
    }

    private var iconForType: (MemoryInsightType) -> String {
        { type in
            switch type {
            case .topTheme:         return "star.fill"
            case .embeddingCluster: return "link"
            case .recurringPattern: return "arrow.triangle.2.circlepath"
            case .unfinishedLoop:   return "arrow.clockwise"
            case .gentleReminder:   return "bell.fill"
            case .connectedThread:  return "link"
            }
        }
    }

    private func labelForType(_ type: MemoryInsightType) -> String {
        switch type {
        case .topTheme:         return "Top theme"
        case .embeddingCluster: return "Connected pattern"
        case .recurringPattern: return "Recurring pattern"
        case .unfinishedLoop:   return "Something keeps returning"
        case .gentleReminder:   return "Gentle reminder"
        case .connectedThread:  return "A connected thread"
        }
    }

    // MARK: - Visual Variants

    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(typeTint)
        }
    }

    private var typeTint: Color {
        switch insight.insightType {
        case .recurringPattern: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
        case .embeddingCluster,
             .connectedThread:  return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
        case .unfinishedLoop:   return Color(red: 0.80, green: 0.55, blue: 0.25).opacity(0.03)
        default:                return .clear
        }
    }

    private var borderGradient: LinearGradient {
        switch variant {
        case .primary:
            return LinearGradient(
                colors: [accentColor.opacity(0.30), NeurolineMemoryOS.Colors.memoryBlue.opacity(0.18)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .accent:
            return LinearGradient(
                colors: [accentColor.opacity(0.22), NeurolineMemoryOS.Colors.border],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .subtle:
            return LinearGradient(
                colors: [NeurolineMemoryOS.Colors.border, NeurolineMemoryOS.Colors.borderSubtle],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    private var shadowColor: Color {
        variant == .primary
            ? accentColor.opacity(0.14)
            : NeurolineMemoryOS.Elevation.card().0
    }

    private var shadowRadius: CGFloat {
        variant == .primary ? 16 : NeurolineMemoryOS.Elevation.card().1
    }

    private var shadowY: CGFloat {
        variant == .primary ? 5 : NeurolineMemoryOS.Elevation.card().3
    }
}

// MARK: - Reflection Hero Card (full component)

// MARK: - Reflection Loading State

private struct ReflectionLoadingStateView: View {
    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            Text("Reflecting on your recent memories…")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)

            ForEach(0..<3, id: \.self) { i in
                ReflectionSkeletonCard(index: i)
            }
        }
    }
}

private struct ReflectionSkeletonCard: View {
    let index: Int
    @State private var shimmer = false

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            RoundedRectangle(cornerRadius: 10)
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(width: 110, height: 22)

            RoundedRectangle(cornerRadius: 6)
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(height: 20)
            RoundedRectangle(cornerRadius: 6)
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(width: 200, height: 20)

            RoundedRectangle(cornerRadius: 4)
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(height: 14)
                .padding(.top, 4)
            RoundedRectangle(cornerRadius: 4)
                .fill(NeurolineMemoryOS.Colors.borderSubtle)
                .frame(width: 160, height: 14)
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Gradients.glassShimmer)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .opacity(shimmer ? 0.45 : 0.90)
        .animation(
            .easeInOut(duration: 1.1).repeatForever(autoreverses: true).delay(Double(index) * 0.18),
            value: shimmer
        )
        .onAppear { shimmer = true }
    }
}

// MARK: - Reflection Empty State

private struct ReflectionEmptyStateView: View {
    let reduceMotion: Bool
    @State private var breathe = false
    @State private var nodeOpacities: [Double] = [0.20, 0.40, 0.18]

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10), lineWidth: 1.5)
                        .frame(width: 96, height: 96)
                        .scaleEffect(breathe ? 1.08 : 0.96)
                        .opacity(breathe ? 0.20 : 0.45)
                        .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true), value: breathe)
                }

                ForEach(0..<3, id: \.self) { i in
                    let angles: [Double] = [0, 120, 240]
                    let angle = angles[i] * .pi / 180.0
                    let r: CGFloat = 44
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.neuralViolet)
                        .frame(width: 4, height: 4)
                        .offset(x: r * CGFloat(cos(angle)), y: r * CGFloat(sin(angle)))
                        .opacity(nodeOpacities[i])
                }

                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 60, height: 60)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28), radius: 16)
                    .scaleEffect(breathe ? 1.04 : 1.0)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 2.6).repeatForever(autoreverses: true),
                        value: breathe
                    )
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.neurolineRounded(22, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                    }
            }
            .frame(width: 110, height: 110)
            .onAppear {
                guard !reduceMotion else { return }
                breathe = true
                let targets: [Double] = [0.55, 0.20, 0.48]
                for i in 0..<3 {
                    withAnimation(
                        .easeInOut(duration: 1.8 + Double(i) * 0.28)
                            .repeatForever(autoreverses: true)
                            .delay(Double(i) * 0.34)
                    ) {
                        nodeOpacities[i] = targets[i]
                    }
                }
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Your patterns will appear here")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Capture a few more thoughts and Neuroline will help you notice what keeps coming back.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
            }
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: 0, y: NeurolineMemoryOS.Elevation.card().3
        )
    }
}

// MARK: - Reflection Error State

private struct ReflectionErrorStateView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            HStack(spacing: NeurolineMemoryOS.Spacing.md) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.09)).frame(width: 40, height: 40)
                    Image(systemName: "exclamationmark.triangle")
                        .font(.neurolineRounded(16, weight: .medium))
                        .foregroundStyle(Color.orange.opacity(0.75))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Couldn't refresh reflections right now")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text(message)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
                Spacer()
            }

            Button(action: onRetry) {
                Text("Try again")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.09))
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(Color.orange.opacity(0.06))
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(Color.orange.opacity(0.22), lineWidth: 1)
            }
        )
    }
}

// MARK: - Reflection Pro Card

private struct ReflectionProCard: View {
    let onUpgrade: () -> Void

    @State private var previewInsight: MemoryInsight?

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            if let previewInsight {
                LockedReflectionPreviewCard(insight: previewInsight)
            } else {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.surfaceElevated)
                    .frame(height: 140)
                    .overlay {
                        ProgressView()
                            .tint(NeurolineMemoryOS.Colors.neuralViolet)
                    }
            }

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("See patterns across 3+ months")
                Text("Unlimited reflections, refreshed daily")
                Text("Ask your memory anything, anytime")
            }
            .font(NeurolineMemoryOS.Typography.body())
            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onUpgrade) {
                Text("Upgrade to Pro")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(NeurolineMemoryOS.Gradients.memoryOrb)
                    .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
            }
            .buttonStyle(MemoryButtonStyle())
            .accessibilityLabel("Upgrade to Pro to unlock deeper reflection")
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15), lineWidth: 1)
            }
        )
        .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08), radius: 14, x: 0, y: 4)
        .task {
            previewInsight = await ProUpsellPreviewProvider.loadPreviewInsight()
        }
    }
}
