import SwiftUI

// MARK: - Reflection - Neuroline Memory OS Design
// A calm personal mirror powered by on-device intelligence

struct ReflectionMemoryOS: View {
    @StateObject private var viewModel = ReflectionViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onOpenSettings: () -> Void = {}
    
    var body: some View {
        ZStack {
            // Fluidic background
            FluidicMemoryBackground()
            
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    // Integrated header with settings button
                    headerSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    // Period label and description
                    introSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    // Insight cards or empty state
                    if (viewModel.isLoading || viewModel.isGenerating) && viewModel.insights.isEmpty {
                        loadingStateSection
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    } else if let error = viewModel.errorMessage {
                        errorStateSection(message: error)
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    } else if viewModel.insights.isEmpty, !viewModel.hasEnoughData {
                        emptyStateSection
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    } else {
                        insightCardsSection
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    Spacer(minLength: 120)
                }
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            await viewModel.loadInsights()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                await viewModel.refreshInsights()
            }
        }
    }
    
    // MARK: - Header Section (Integrated, Full-Screen)
    
    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                // Title
                Text("Reflection")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    // Period label
                    Text("THIS MONTH")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        .textCase(.uppercase)
                        .kerning(0.8)
                    
                    // Privacy badge
                    OnDeviceMemoryBadge()
                }
            }
            
            Spacer()
            
            // Settings button (top-right)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.neurolineRounded(18, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.surfaceElevated)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
                    )
                    .shadow(
                        color: NeurolineMemoryOS.Elevation.card().0,
                        radius: 8,
                        x: 0,
                        y: 2
                    )
            }
            .buttonStyle(MemoryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Intro Section
    
    private var introSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Reflections from your recent thoughts")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            
            Spacer()
            
            // Refresh button
            Button {
                Task { await viewModel.refreshInsights() }
            } label: {
                HStack(spacing: 6) {
                    if viewModel.isGenerating {
                        ProgressView()
                            .tint(NeurolineMemoryOS.Colors.neuralViolet)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.neurolineRounded(12, weight: .semibold))
                    }
                    
                    Text("Refresh")
                        .font(NeurolineMemoryOS.Typography.caption())
                }
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1))
                .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(viewModel.isGenerating)
        }
    }
    
    // MARK: - Loading State
    
    private var loadingStateSection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ProgressView()
                .tint(NeurolineMemoryOS.Colors.neuralViolet)
            
            Text("Preparing your reflections...")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
    }
    
    // MARK: - Error State
    
    private func errorStateSection(message: String) -> some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "exclamationmark.triangle")
                .font(.neurolineRounded(18, weight: .medium))
                .foregroundStyle(Color.orange)
            
            Text(message)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(Color.orange.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }
    
    // MARK: - Empty State
    
    private var emptyStateSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Animated icon
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15), lineWidth: 2)
                        .frame(width: 60, height: 60)
                        .scaleEffect(breatheScale)
                        .opacity(breatheOpacity)
                }
                
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.08),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 30
                        )
                    )
                    .frame(width: 50, height: 50)
                
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(22, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
            .frame(height: 70)
            .padding(.bottom, NeurolineMemoryOS.Spacing.sm)
            
            // Content
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Your patterns will appear here")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("Capture a few more thoughts and Neuroline will help you notice what keeps coming back.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(3)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .onAppear {
            startBreathingAnimation()
        }
    }
    
    // MARK: - Insight Cards Section
    
    private var insightCardsSection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            ForEach(Array(viewModel.insights.prefix(4).enumerated()), id: \.element.id) { index, insight in
                ReflectionInsightCard(
                    insight: insight,
                    variant: cardVariant(for: index)
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .animation(
                    reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle.delay(Double(index) * 0.08),
                    value: viewModel.insights.count
                )
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func cardVariant(for index: Int) -> ReflectionCardVariant {
        switch index {
        case 0: return .primary
        case 1: return .accent
        case 2: return .subtle
        default: return .subtle
        }
    }
    
    @State private var breatheScale: CGFloat = 1.0
    @State private var breatheOpacity: Double = 0.6
    
    private func startBreathingAnimation() {
        guard !reduceMotion else { return }
        
        withAnimation(
            .easeInOut(duration: 2.0)
            .repeatForever(autoreverses: true)
        ) {
            breatheScale = 1.2
            breatheOpacity = 0.2
        }
    }
}

// MARK: - Reflection Insight Card

enum ReflectionCardVariant {
    case primary
    case accent
    case subtle
}

struct ReflectionInsightCard: View {
    let insight: MemoryInsight
    let variant: ReflectionCardVariant
    
    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Type label with icon
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: iconForType(insight.insightType))
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(labelColor)
                
                Text(labelForType(insight.insightType))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(labelColor)
                    .textCase(.uppercase)
                    .kerning(0.8)
            }
            
            // Title
            Text(insight.title)
                .font(titleFont)
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(2)
            
            // Summary
            Text(insight.summary)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(4)
            
            // Evidence count
            if insight.evidenceThoughtIds.count > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "link.circle.fill")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    
                    Text("Based on \(insight.evidenceThoughtIds.count) thought\(insight.evidenceThoughtIds.count == 1 ? "" : "s")")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                .padding(.top, 4)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundGradient)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(borderGradient, lineWidth: borderWidth)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .shadow(
            color: shadowColor,
            radius: shadowRadius,
            x: 0,
            y: shadowY
        )
    }
    
    // MARK: - Computed Properties
    
    private var titleFont: Font {
        variant == .primary
            ? NeurolineMemoryOS.Typography.sectionTitle()
            : NeurolineMemoryOS.Typography.cardTitle()
    }
    
    private var labelColor: Color {
        switch variant {
        case .primary:
            return NeurolineMemoryOS.Colors.neuralViolet
        case .accent:
            return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.8)
        case .subtle:
            return NeurolineMemoryOS.Colors.textTertiary
        }
    }
    
    private var backgroundGradient: LinearGradient {
        switch variant {
        case .primary:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.surfaceElevated,
                    NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.3)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .accent:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.4),
                    NeurolineMemoryOS.Colors.surfaceElevated
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .subtle:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.surfaceElevated,
                    NeurolineMemoryOS.Colors.surfaceElevated
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    private var borderGradient: LinearGradient {
        switch variant {
        case .primary:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .accent:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.25),
                    NeurolineMemoryOS.Colors.border
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .subtle:
            return LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.border,
                    NeurolineMemoryOS.Colors.borderSubtle
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    private var borderWidth: CGFloat {
        variant == .primary ? 1.5 : 1.0
    }
    
    private var shadowColor: Color {
        variant == .primary
            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15)
            : NeurolineMemoryOS.Elevation.card().0
    }
    
    private var shadowRadius: CGFloat {
        variant == .primary ? 16 : NeurolineMemoryOS.Elevation.card().1
    }
    
    private var shadowY: CGFloat {
        variant == .primary ? 4 : NeurolineMemoryOS.Elevation.card().3
    }
    
    // MARK: - Helper Methods
    
    private func iconForType(_ type: MemoryInsightType) -> String {
        switch type {
        case .topTheme: return "star.circle.fill"
        case .embeddingCluster: return "link.circle.fill"
        case .recurringPattern: return "arrow.triangle.2.circlepath.circle.fill"
        case .unfinishedLoop: return "arrow.clockwise.circle.fill"
        case .gentleReminder: return "bell.circle.fill"
        case .connectedThread: return "link.circle.fill"
        }
    }
    
    private func labelForType(_ type: MemoryInsightType) -> String {
        switch type {
        case .topTheme: return "Top theme"
        case .embeddingCluster: return "Connected pattern"
        case .recurringPattern: return "Recurring pattern"
        case .unfinishedLoop: return "Something keeps coming back"
        case .gentleReminder: return "Gentle reminder"
        case .connectedThread: return "A connected thread"
        }
    }
}
