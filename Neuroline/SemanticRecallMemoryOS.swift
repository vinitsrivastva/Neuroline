import SwiftUI

// MARK: - Memory Recall Screen

struct SemanticRecallMemoryOS: View {
    @StateObject private var viewModel = SemanticRecallViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isQueryFocused: Bool

    // Free / Pro access tracking
    @AppStorage("neuroline.isPro")   private var isPro: Bool = false
    @AppStorage("recall.day")        private var recallDayStr: String = ""
    @AppStorage("recall.count")      private var recallCountStored: Int = 0

    @State private var showProUpgrade = false
    @State private var headerAppeared = false

    private static let rotatingPlaceholders = [
        "What have I been anxious about lately?",
        "What ideas keep coming back?",
        "How have I changed this month?"
    ]

    // MARK: - Body

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            if !rc.config.featureMemoryRecallEnabled {
                FeatureTemporarilyUnavailableView()
            } else {
                recallContent
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear { headerAppeared = true }
        .task {
            guard rc.config.featureMemoryRecallEnabled else { return }
            await viewModel.loadSuggestions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                guard rc.config.featureMemoryRecallEnabled else { return }
                await viewModel.loadSuggestions()
            }
        }
        .sheet(isPresented: $showProUpgrade) {
            NeurolineProView(
                onDismiss: { showProUpgrade = false },
                mode: .inAppUpgrade,
                upgradeSource: .recallLimit
            )
        }
    }

    @ViewBuilder
    private var recallContent: some View {
        ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    headerSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -12)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerAppeared
                        )

                    recallInputField
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -8)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.06),
                            value: headerAppeared
                        )

                    screenContent
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .padding(.bottom, 110)
                }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Memory Recall")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                OnDeviceMemoryBadge()

                Spacer()

                recallAccessChip
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var recallAccessChip: some View {
        if isPro {
            if rc.config.showProBadge {
                HStack(spacing: 4) {
                    Image(systemName: "infinity")
                        .font(.neurolineRounded(10, weight: .bold))
                    Text("Pro")
                        .font(NeurolineMemoryOS.Typography.micro())
                }
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
                .clipShape(Capsule())
            }
        } else {
            let cap = PlanLimitsProvider.freeDailyRecallCap(isPro: isPro, config: rc.config)
            let remaining = cap == Int.max ? Int.max : max(0, cap - recallsUsedToday)
            HStack(spacing: 5) {
                Circle()
                    .fill(remaining > 0
                        ? NeurolineMemoryOS.Colors.neuralViolet
                        : NeurolineMemoryOS.Colors.textTertiary.opacity(0.5))
                    .frame(width: 5, height: 5)
                Text(freeRecallChipLabel(remaining: remaining, cap: cap))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(remaining > 0
                        ? NeurolineMemoryOS.Colors.textSecondary
                        : NeurolineMemoryOS.Colors.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(NeurolineMemoryOS.Colors.surfaceTinted)
            .clipShape(Capsule())
        }
    }

    private func freeRecallChipLabel(remaining: Int, cap: Int) -> String {
        if cap == Int.max { return "Unlimited recall" }
        if cap <= 0 { return "Limit reached" }
        if remaining <= 0 { return "Limit reached" }
        if cap == 1 { return "1 recall today" }
        return "\(remaining) recalls today"
    }

    // MARK: - Recall Input

    private var recallInputField: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "sparkles")
                .font(.neurolineRounded(16, weight: .medium))
                .foregroundStyle(
                    isQueryFocused
                        ? NeurolineMemoryOS.Colors.neuralViolet
                        : NeurolineMemoryOS.Colors.textTertiary
                )
                .animation(NeurolineMemoryOS.Motion.spring, value: isQueryFocused)

            ZStack(alignment: .leading) {
                if viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    RecallRotatingPlaceholder(
                        suggestions: Self.rotatingPlaceholders,
                        reduceMotion: reduceMotion
                    )
                    .allowsHitTesting(false)
                }

                TextField("", text: $viewModel.query)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .textInputAutocapitalization(.sentences)
                    .autocorrectionDisabled()
                    .focused($isQueryFocused)
                    .submitLabel(.send)
                    .onSubmit { submitRecall() }
            }

            Button { submitRecall() } label: {
                ZStack {
                    Circle()
                        .fill(
                            canSubmit
                                ? NeurolineMemoryOS.Gradients.memoryOrb
                                : LinearGradient(
                                    colors: [NeurolineMemoryOS.Colors.surfaceTinted,
                                             NeurolineMemoryOS.Colors.surfaceTinted],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                        )
                        .frame(width: 36, height: 36)

                    Image(systemName: "arrow.up")
                        .font(.neurolineRounded(14, weight: .semibold))
                        .foregroundStyle(canSubmit ? .white : NeurolineMemoryOS.Colors.textTertiary)
                }
            }
            .disabled(!canSubmit)
            .buttonStyle(MemoryButtonStyle())
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay {
            RecallInputGradientBorder(isFocused: isQueryFocused, reduceMotion: reduceMotion)
        }
        .shadow(
            color: isQueryFocused
                ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.14)
                : NeurolineMemoryOS.Elevation.card().0,
            radius: isQueryFocused ? 20 : NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .animation(NeurolineMemoryOS.Motion.springGentle, value: isQueryFocused)
    }

    // MARK: - Content Router

    @ViewBuilder
    private var screenContent: some View {
        // Free limit reached (and no existing answer to show)
        if !isPro && hasReachedDailyLimit && viewModel.answer == nil && !viewModel.isSearching {
            RecallLimitCard(onUpgrade: { showProUpgrade = true })
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                .transition(.opacity.combined(with: .move(edge: .top)))

        // Searching state
        } else if viewModel.isSearching {
            RecallLoadingView(statusMessage: viewModel.statusMessage)
                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))

        // Result state — conversational answer + source memories
        } else if let answer = viewModel.answer {
            VStack(spacing: 0) {
                MemoryAnswerCard(answer: answer)
                    .padding(.top, NeurolineMemoryOS.Spacing.xl)

                if let error = viewModel.errorMessage {
                    recallErrorBanner(error)
                        .padding(.top, NeurolineMemoryOS.Spacing.md)
                }

                if !allSourceMemories.isEmpty {
                    fromYourMemoriesSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                } else if viewModel.matchQuality == .none {
                    noMatchCard
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                }

                if !isPro {
                    ProUpgradeNudge(onUpgrade: { showProUpgrade = true })
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                }

                clearButton
                    .padding(.top, NeurolineMemoryOS.Spacing.xxl)
            }

        // Empty / ready state
        } else {
            VStack(spacing: 0) {
                if !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    readyToAskHint
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    RecallEmptyState(reduceMotion: reduceMotion)
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)

                    if !viewModel.suggestions.isEmpty {
                        suggestionsSection
                            .padding(.top, NeurolineMemoryOS.Spacing.lg)
                    }
                }
            }
        }
    }

    // MARK: - Ready to Ask Hint

    private var readyToAskHint: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
                    .frame(width: 36, height: 36)
                Image(systemName: "arrow.right.circle.fill")
                    .font(.neurolineRounded(16, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Ready to recall")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("Recall uses your saved memories")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            Spacer()
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.20), lineWidth: 1)
            }
        )
    }

    // MARK: - Suggestions

    private var suggestionsSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            Text("SUGGESTIONS")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .kerning(1.0)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    ForEach(Array(viewModel.suggestions.prefix(5).enumerated()), id: \.element.id) { index, suggestion in
                        Button {
                            Task { await viewModel.selectSuggestion(suggestion) }
                        } label: {
                            RecallSuggestionChip(title: suggestion.title)
                        }
                        .buttonStyle(MemoryButtonStyle())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .animation(
                            reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle.delay(Double(index) * 0.06),
                            value: viewModel.suggestions.count
                        )
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    // MARK: - Source Memories

    private var allSourceMemories: [(result: VectorSearchResult, quality: RecallMatchQuality)] {
        viewModel.results.map { ($0, RecallMatchQuality.strong) }
            + viewModel.possibleResults.map { ($0, RecallMatchQuality.possible) }
    }

    private var fromYourMemoriesSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: "tray.full")
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                Text("From your memories")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Spacer()
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ForEach(Array(allSourceMemories.enumerated()), id: \.element.result.id) { index, item in
                    ConnectedMemoryCard(
                        content: excerpt(item.result.thought.content),
                        timestamp: relativeTime(item.result.thought.createdAt),
                        tags: item.result.thought.tags,
                        score: item.result.score,
                        quality: item.quality,
                        mergedDuplicateBadge: item.result.mergedDuplicateCount > 1
                            ? "Repeated \(item.result.mergedDuplicateCount)×"
                            : nil,
                        animationDelay: Double(index) * 0.06
                    )
                }
            }
        }
    }

    // MARK: - No Match

    private var noMatchCard: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.textTertiary.opacity(0.08))
                        .frame(width: 36, height: 36)
                    Image(systemName: "questionmark")
                        .font(.neurolineRounded(14, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                Text("No strong memory match found yet")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            }
            Text("Try a more specific thought, person, topic, or feeling. The more you capture, the better recall becomes.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.surfaceElevated)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
            }
        )
    }

    // MARK: - Error Banner

    private func recallErrorBanner(_ message: String) -> some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .font(.neurolineRounded(13, weight: .medium))
                .foregroundStyle(Color.orange.opacity(0.80))
            Text(message)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(2)
        }
        .padding(NeurolineMemoryOS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.07))
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.25), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
    }

    // MARK: - Clear Button

    private var clearButton: some View {
        Button {
            withAnimation(NeurolineMemoryOS.Motion.spring) {
                viewModel.clear()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.neurolineRounded(11, weight: .semibold))
                Text("Clear")
                    .font(NeurolineMemoryOS.Typography.caption())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.5))
            .clipShape(Capsule())
        }
        .buttonStyle(MemoryButtonStyle())
        .frame(maxWidth: .infinity)
    }

    // MARK: - Logic Helpers

    private var canSubmit: Bool {
        !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !viewModel.isSearching
            && (isPro || !hasReachedDailyLimit)
    }

    private var hasReachedDailyLimit: Bool {
        let cap = PlanLimitsProvider.freeDailyRecallCap(isPro: isPro, config: rc.config)
        guard cap < Int.max else { return false }
        return recallsUsedToday >= cap
    }

    private var recallsUsedToday: Int {
        recallDayStr == todayString() ? recallCountStored : 0
    }

    private func submitRecall() {
        guard canSubmit else {
            if !isPro && hasReachedDailyLimit { showProUpgrade = true }
            return
        }
        isQueryFocused = false
        Task {
            await viewModel.ask()
            if !isPro && viewModel.answer != nil {
                recordRecallUsed()
            }
        }
    }

    private func recordRecallUsed() {
        let today = todayString()
        if recallDayStr == today {
            recallCountStored += 1
        } else {
            recallDayStr = today
            recallCountStored = 1
        }
    }

    private func todayString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func excerpt(_ text: String, limit: Int = 130) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > limit else { return t }
        return String(t.prefix(limit)) + "…"
    }

    private func relativeTime(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Recall Empty State

private struct RecallEmptyState: View {
    let reduceMotion: Bool
    @State private var breathe = false
    @State private var ring1Scale: CGFloat = 1.0
    @State private var ring2Scale: CGFloat = 1.0
    @State private var nodeOpacities: [Double] = [0.25, 0.45, 0.20, 0.55, 0.30]

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            // Memory orb visual
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10), lineWidth: 1.5)
                        .frame(width: 134, height: 134)
                        .scaleEffect(ring1Scale)
                        .opacity(ring1Scale > 1.08 ? 0.12 : 0.38)
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.07), lineWidth: 1)
                        .frame(width: 164, height: 164)
                        .scaleEffect(ring2Scale)
                        .opacity(ring2Scale > 1.08 ? 0.08 : 0.25)
                }

                // Satellite nodes
                ForEach(0..<5, id: \.self) { i in
                    let angle = Double(i) * 72.0 * .pi / 180.0
                    let r: CGFloat = 72
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.neuralViolet)
                        .frame(width: 4, height: 4)
                        .offset(x: r * CGFloat(cos(angle)), y: r * CGFloat(sin(angle)))
                        .opacity(nodeOpacities[i])
                }

                // Core orb
                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 76, height: 76)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35), radius: 22)
                    .scaleEffect(breathe ? 1.05 : 1.0)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 2.8).repeatForever(autoreverses: true),
                        value: breathe
                    )
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.neurolineRounded(28, weight: .medium))
                            .foregroundStyle(.white.opacity(0.90))
                    }
            }
            .frame(width: 190, height: 190)
            .onAppear {
                guard !reduceMotion else { return }
                breathe = true
                withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) {
                    ring1Scale = 1.14
                }
                withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true).delay(0.7)) {
                    ring2Scale = 1.11
                }
                let targets: [Double] = [0.55, 0.18, 0.62, 0.24, 0.48]
                for i in 0..<5 {
                    withAnimation(
                        .easeInOut(duration: 1.8 + Double(i) * 0.26)
                            .repeatForever(autoreverses: true)
                            .delay(Double(i) * 0.32)
                    ) {
                        nodeOpacities[i] = targets[i]
                    }
                }
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Ask your memory anything")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Recall surfaces patterns, connections, and thoughts you've saved — from your saved memories.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, NeurolineMemoryOS.Spacing.lg)
    }
}

// MARK: - Recall Loading View

private struct RecallLoadingView: View {
    let statusMessage: String?
    @State private var orbScale: CGFloat = 1.0
    @State private var ring1Scale: CGFloat = 1.0
    @State private var ring1Opacity: Double = 0.45
    @State private var ring2Scale: CGFloat = 1.0
    @State private var ring2Opacity: Double = 0.30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(ring1Opacity), lineWidth: 2)
                        .frame(width: 92, height: 92)
                        .scaleEffect(ring1Scale)
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.memoryBlue.opacity(ring2Opacity), lineWidth: 1.5)
                        .frame(width: 118, height: 118)
                        .scaleEffect(ring2Scale)
                }

                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 62, height: 62)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.40), radius: 16)
                    .scaleEffect(orbScale)
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.neurolineRounded(22, weight: .medium))
                            .foregroundStyle(.white.opacity(0.90))
                    }
            }
            .frame(width: 140, height: 140)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) {
                    orbScale = 1.07
                }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                    ring1Scale = 1.75
                    ring1Opacity = 0.0
                }
                withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(0.55)) {
                    ring2Scale = 1.65
                    ring2Opacity = 0.0
                }
            }

            Text(statusMessage ?? "Tracing connected thoughts...")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .animation(.easeInOut(duration: 0.3), value: statusMessage)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, NeurolineMemoryOS.Spacing.xl)
    }
}

// MARK: - Rotating Placeholder

private struct RecallRotatingPlaceholder: View {
    let suggestions: [String]
    let reduceMotion: Bool

    @State private var index = 0
    @State private var opacity: Double = 1

    private let interval: TimeInterval = 3

    var body: some View {
        Text(suggestions.isEmpty ? "" : suggestions[index % suggestions.count])
            .font(NeurolineMemoryOS.Typography.body())
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            .lineLimit(2)
            .opacity(opacity)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.45), value: opacity)
            .task(id: suggestions.count) { await rotateSuggestions() }
    }

    private func rotateSuggestions() async {
        guard suggestions.count > 1, !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.35)) { opacity = 0 }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            index = (index + 1) % suggestions.count
            withAnimation(.easeIn(duration: 0.35)) { opacity = 1 }
        }
    }
}

// MARK: - Animated Gradient Input Border

private struct RecallInputGradientBorder: View {
    let isFocused: Bool
    let reduceMotion: Bool

    @State private var phase: CGFloat = 0

    var body: some View {
        RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
            .strokeBorder(borderStyle, lineWidth: isFocused ? 1.5 : 1)
            .animation(NeurolineMemoryOS.Motion.spring, value: isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused && !reduceMotion {
                    withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) { phase = 1 }
                } else {
                    phase = 0
                }
            }
            .onAppear {
                guard isFocused, !reduceMotion else { return }
                withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) { phase = 1 }
            }
    }

    private var borderStyle: AnyShapeStyle {
        if isFocused {
            AnyShapeStyle(
                LinearGradient(
                    colors: [
                        NeurolineMemoryOS.Colors.neuralViolet,
                        NeurolineMemoryOS.Colors.memoryBlue,
                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85)
                    ],
                    startPoint: UnitPoint(x: -0.25 + phase, y: 0),
                    endPoint: UnitPoint(x: 0.75 + phase, y: 1)
                )
            )
        } else {
            AnyShapeStyle(NeurolineMemoryOS.Colors.border)
        }
    }
}

// MARK: - Memory Answer Card

private struct MemoryAnswerCard: View {
    let answer: String
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.18),
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.14)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)
                    Image(systemName: "sparkles")
                        .font(.neurolineRounded(13, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                }
                Text("Memory")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                Spacer()
            }

            Text(answer)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.surfaceElevated,
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.20)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
        )
        .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.14), radius: 20, x: 0, y: 6)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 10)
        .onAppear {
            withAnimation(reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)) {
                appeared = true
            }
        }
    }
}

// MARK: - Connected Memory Card

private struct ConnectedMemoryCard: View {
    let content: String
    let timestamp: String
    let tags: [String]
    let score: Float
    let quality: RecallMatchQuality
    let mergedDuplicateBadge: String?
    let animationDelay: Double
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.sm) {
                Circle()
                    .fill(nodeColor)
                    .frame(width: 7, height: 7)
                    .padding(.top, 6)

                Text(content)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(3)
                    .lineLimit(4)
            }

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text(timestamp)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)

                if let badge = mergedDuplicateBadge {
                    Text(badge)
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.85))
                        .clipShape(Capsule())
                }

                if let firstTag = tags.first {
                    Text("#\(firstTag)")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.65))
                }

                #if DEBUG
                Spacer()
                Text(String(format: "%.2f", score))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .monospacedDigit()
                #endif
            }
            .padding(.leading, 19)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            }
        )
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 6)
        .onAppear {
            withAnimation(
                reduceMotion ? .none : .spring(response: 0.5, dampingFraction: 0.82).delay(animationDelay)
            ) {
                appeared = true
            }
        }
    }

    private var nodeColor: Color {
        quality == .strong
            ? NeurolineMemoryOS.Colors.neuralViolet
            : NeurolineMemoryOS.Colors.memoryBlue.opacity(0.55)
    }

    private var borderColor: Color {
        quality == .strong
            ? NeurolineMemoryOS.Colors.border
            : NeurolineMemoryOS.Colors.borderSubtle
    }
}

// MARK: - Recall Suggestion Chip

private struct RecallSuggestionChip: View {
    let title: String

    var body: some View {
        Text(title)
            .font(NeurolineMemoryOS.Typography.caption())
            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.09))
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.pill, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.20), lineWidth: 1)
            )
            .clipShape(Capsule())
    }
}

// MARK: - Recall Limit Card

private struct RecallLimitCard: View {
    let onUpgrade: () -> Void
    @State private var glowOpacity: Double = 0.28
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(glowOpacity), lineWidth: 1.5)
                        .frame(width: 82, height: 82)
                        .onAppear {
                            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                                glowOpacity = 0.07
                            }
                        }
                }
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08))
                    .frame(width: 68, height: 68)
                Image(systemName: "moon.zzz")
                    .font(.neurolineRounded(26, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("You've used your recall for today")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Free access includes 1 recall per day. Return tomorrow, or unlock unlimited memory recall with Pro.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }

            VStack(spacing: 10) {
                RecallProFeatureRow(icon: "infinity",    text: "Unlimited memory recall")
                RecallProFeatureRow(icon: "sparkles",    text: "Deeper memory resurfacing")
                RecallProFeatureRow(icon: "link",        text: "Connected thought history")
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.05))
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))

            Button(action: onUpgrade) {
                Text("Unlock Pro Recall")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(NeurolineMemoryOS.Gradients.memoryOrb)
                    .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
            }
            .buttonStyle(MemoryButtonStyle())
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
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
    }
}

private struct RecallProFeatureRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Image(systemName: icon)
                .font(.neurolineRounded(12, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 20)
            Text(text)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            Spacer()
        }
    }
}

// MARK: - Pro Upgrade Nudge (post-recall, free users)

private struct ProUpgradeNudge: View {
    let onUpgrade: () -> Void

    var body: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pro: Unlimited memory recall")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("Access your full memory layer, anytime.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            Spacer()
            Button(action: onUpgrade) {
                Text("Unlock")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(NeurolineMemoryOS.Colors.neuralViolet)
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.05))
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15), lineWidth: 1)
            }
        )
    }
}

// MARK: - Public back-compat types
// These keep build compatibility if any other file references them.

struct MemorySuggestionChip: View {
    let title: String
    var body: some View {
        Text(title)
            .font(NeurolineMemoryOS.Typography.caption())
            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.pill, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.20), lineWidth: 1)
            )
            .clipShape(Capsule())
    }
}

struct MemoryFragmentCard: View {
    let content: String
    let timestamp: String
    let tags: [String]
    let score: Float
    let quality: RecallMatchQuality

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.sm) {
                Circle()
                    .fill(quality == .strong
                        ? NeurolineMemoryOS.Colors.neuralViolet
                        : NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6))
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                Text(content)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(3)
            }
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text(timestamp)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                if let firstTag = tags.first {
                    Text("#\(firstTag)")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.70))
                }
                #if DEBUG
                Spacer()
                Text(String(format: "%.2f", score))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .monospacedDigit()
                #endif
            }
            .padding(.leading, 20)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(
                    quality == .strong
                        ? NeurolineMemoryOS.Colors.border
                        : NeurolineMemoryOS.Colors.borderSubtle,
                    lineWidth: 1
                )
        )
    }
}
