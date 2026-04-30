import SwiftUI

// MARK: - Semantic Recall - Neuroline Memory OS Design
// A private semantic memory interface for asking your mind anything

struct SemanticRecallMemoryOS: View {
    @StateObject private var viewModel = SemanticRecallViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isQueryFocused: Bool
    
    var body: some View {
        ZStack {
            // Fluidic background
            FluidicMemoryBackground()
            
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    // Integrated title area (no detached header)
                    titleSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    // Ask your memory search field
                    searchFieldSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    // Suggestion chips or empty state
                    if viewModel.answer == nil && !viewModel.isSearching {
                        if viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            emptyStateSection
                                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                            
                            if !viewModel.suggestions.isEmpty {
                                suggestionsSection
                                    .padding(.top, NeurolineMemoryOS.Spacing.lg)
                                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                            }
                        } else {
                            // Query entered but not submitted
                            readyToAskHint
                                .padding(.top, NeurolineMemoryOS.Spacing.xl)
                                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        }
                    }
                    
                    // Searching state
                    if viewModel.isSearching {
                        searchingStateSection
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // Answer card
                    if let answer = viewModel.answer {
                        answerSection(answer: answer)
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // Error state
                    if let error = viewModel.errorMessage {
                        errorSection(message: error)
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // Linked memories
                    if !viewModel.results.isEmpty {
                        linkedMemoriesSection(title: "Linked Memories", results: viewModel.results, quality: .strong)
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // Possible matches
                    if !viewModel.possibleResults.isEmpty {
                        linkedMemoriesSection(title: "Possible Matches", results: viewModel.possibleResults, quality: .possible)
                            .padding(.top, NeurolineMemoryOS.Spacing.lg)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // No matches state
                    if viewModel.matchQuality == .none && viewModel.answer != nil && viewModel.results.isEmpty && viewModel.possibleResults.isEmpty {
                        noMatchesSection
                            .padding(.top, NeurolineMemoryOS.Spacing.xl)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    }
                    
                    // Clear button
                    if viewModel.answer != nil || !viewModel.query.isEmpty {
                        clearButton
                            .padding(.top, NeurolineMemoryOS.Spacing.xxl)
                    }
                    
                    Spacer(minLength: 100)
                }
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            await viewModel.loadSuggestions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                await viewModel.loadSuggestions()
            }
        }
    }
    
    // MARK: - Title Section (Integrated, No Header Bar)
    
    private var titleSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            // Title
            Text("Semantic Recall")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                // Section label
                Text("ASK NEUROLINE")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .textCase(.uppercase)
                    .kerning(0.8)
                
                // Privacy badge
                OnDeviceMemoryBadge()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Search Field Section
    
    private var searchFieldSection: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            // Search icon
            Image(systemName: "magnifyingglass")
                .font(.neurolineRounded(16, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            
            // Text field
            TextField("Ask your memory anything...", text: $viewModel.query)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isQueryFocused)
                .submitLabel(.search)
                .onSubmit {
                    Task { await viewModel.ask() }
                }
            
            // Submit button
            Button {
                isQueryFocused = false
                Task { await viewModel.ask() }
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            canSubmitQuery
                                ? NeurolineMemoryOS.Gradients.memoryOrb
                                : LinearGradient(
                                    colors: [
                                        NeurolineMemoryOS.Colors.surfaceTinted,
                                        NeurolineMemoryOS.Colors.surfaceTinted
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: "arrow.right")
                        .font(.neurolineRounded(14, weight: .semibold))
                        .foregroundStyle(canSubmitQuery ? .white : NeurolineMemoryOS.Colors.textTertiary)
                }
            }
            .disabled(!canSubmitQuery || viewModel.isSearching)
            .buttonStyle(MemoryButtonStyle())
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        isQueryFocused
                            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4)
                            : NeurolineMemoryOS.Colors.border,
                        lineWidth: isQueryFocused ? 1.5 : 1
                    )
            }
        )
        .shadow(
            color: isQueryFocused
                ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15)
                : NeurolineMemoryOS.Elevation.card().0,
            radius: isQueryFocused ? 16 : NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .animation(NeurolineMemoryOS.Motion.springGentle, value: isQueryFocused)
    }
    
    // MARK: - Empty State Section
    
    private var emptyStateSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Animated memory icon
            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15), lineWidth: 2)
                        .frame(width: 60, height: 60)
                        .scaleEffect(pulseScale)
                        .opacity(pulseOpacity)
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
                
                Image(systemName: "brain.head.profile")
                    .font(.neurolineRounded(22, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
            .frame(height: 70)
            .padding(.bottom, NeurolineMemoryOS.Spacing.sm)
            
            // Content
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Ask your memory anything")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("Recall runs locally on this device.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                
                Text("Suggestions are generated from your local memories.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .padding(.top, 2)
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
    }
    
    // MARK: - Suggestions Section
    
    private var suggestionsSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            Text("Suggestions")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .textCase(.uppercase)
                .kerning(0.6)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    ForEach(Array(viewModel.suggestions.prefix(4).enumerated()), id: \.element.id) { index, suggestion in
                        Button {
                            Task { await viewModel.selectSuggestion(suggestion) }
                        } label: {
                            MemorySuggestionChip(title: suggestion.title)
                        }
                        .buttonStyle(MemoryButtonStyle())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .animation(
                            reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle.delay(Double(index) * 0.05),
                            value: viewModel.suggestions.count
                        )
                    }
                }
            }
        }
    }
    
    // MARK: - Ready to Ask Hint
    
    private var readyToAskHint: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "arrow.right.circle")
                .font(.neurolineRounded(18, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Tap ask to search your memories")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("Recall runs locally on this device")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
    
    // MARK: - Searching State Section
    
    private var searchingStateSection: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ProgressView()
                .tint(NeurolineMemoryOS.Colors.neuralViolet)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.statusMessage ?? "Searching your local memories...")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3), lineWidth: 1)
        )
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
    
    // MARK: - Answer Section
    
    private func answerSection(answer: String) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Answer icon
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                
                Text("Memory Answer")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .textCase(.uppercase)
                    .kerning(0.6)
            }
            
            // Answer text
            Text(answer)
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(5)
            
            // On-device indicator
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                
                Text("Answered on device")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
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
                                NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.3)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
        )
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15),
            radius: 16,
            x: 0,
            y: 4
        )
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
    
    // MARK: - Error Section
    
    private func errorSection(message: String) -> some View {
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
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
    
    // MARK: - Linked Memories Section
    
    private func linkedMemoriesSection(title: String, results: [VectorSearchResult], quality: RecallMatchQuality) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            // Section header
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: quality == .strong ? "link" : "sparkle")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                
                Text(title)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .textCase(.uppercase)
                    .kerning(0.6)
                
                Spacer()
                
                Text("\(results.count)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(NeurolineMemoryOS.Colors.surfaceTinted)
                    .clipShape(Capsule())
            }
            
            // Memory fragments
            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                    MemoryFragmentCard(
                        content: excerpt(result.thought.content),
                        timestamp: relativeTime(result.thought.createdAt),
                        tags: result.thought.tags,
                        score: result.score,
                        quality: quality
                    )
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .animation(
                        reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle.delay(Double(index) * 0.05),
                        value: results.count
                    )
                }
            }
        }
    }
    
    // MARK: - No Matches Section
    
    private var noMatchesSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(16, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                
                Text("Not enough related memories yet")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            }
            
            Text("Try a simpler phrase, or capture more thoughts over time.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
        )
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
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
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.5))
            .clipShape(Capsule())
        }
        .buttonStyle(MemoryButtonStyle())
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Computed Properties
    
    private var canSubmitQuery: Bool {
        !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isSearching
    }
    
    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: Double = 0.6
    
    private var animationBinding: Binding<Bool> {
        Binding(
            get: { !reduceMotion },
            set: { _ in }
        )
    }
    
    // MARK: - Helper Methods
    
    private func excerpt(_ text: String, limit: Int = 120) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > limit else { return cleaned }
        let end = cleaned.index(cleaned.startIndex, offsetBy: limit)
        return String(cleaned[..<end]) + "..."
    }
    
    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Memory Suggestion Chip

struct MemorySuggestionChip: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(NeurolineMemoryOS.Typography.caption())
            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.pill, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.2), lineWidth: 1)
            )
            .clipShape(Capsule())
    }
}

// MARK: - Memory Fragment Card

struct MemoryFragmentCard: View {
    let content: String
    let timestamp: String
    let tags: [String]
    let score: Float
    let quality: RecallMatchQuality
    
    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            // Memory content
            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.sm) {
                // Connection indicator
                Circle()
                    .fill(indicatorColor)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                
                Text(content)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(3)
            }
            
            // Metadata
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                // Timestamp
                Text(timestamp)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                
                // Tags
                if let firstTag = tags.first {
                    Text("#\(firstTag)")
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.7))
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
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }
    
    private var indicatorColor: Color {
        quality == .strong
            ? NeurolineMemoryOS.Colors.neuralViolet
            : NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6)
    }
    
    private var borderColor: Color {
        quality == .strong
            ? NeurolineMemoryOS.Colors.border
            : NeurolineMemoryOS.Colors.borderSubtle
    }
}

// MARK: - View Extensions

extension SemanticRecallMemoryOS {
    // Animate pulse on appear
    func startPulseAnimation() {
        guard !reduceMotion else { return }
        
        withAnimation(
            .easeInOut(duration: 2.0)
            .repeatForever(autoreverses: true)
        ) {
            pulseScale = 1.2
            pulseOpacity = 0.2
        }
    }
}
