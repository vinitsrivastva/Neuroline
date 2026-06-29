import SwiftUI

struct IntentionsMemoryOS: View {
    @ObservedObject var viewModel: IntentionsViewModel
    var isSheetPresentation: Bool

    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var headerAppeared = false

    init(viewModel: IntentionsViewModel, isSheetPresentation: Bool = true) {
        self.viewModel = viewModel
        self.isSheetPresentation = isSheetPresentation
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    headerSection
                        .padding(.top, isSheetPresentation ? NeurolineMemoryOS.Spacing.md : NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -12)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerAppeared
                        )

                    if viewModel.isLoading && viewModel.openIntentions.isEmpty {
                        loadingState
                    } else if let error = viewModel.errorMessage, viewModel.openIntentions.isEmpty {
                        errorState(error)
                    } else if viewModel.openIntentions.isEmpty {
                        emptyState
                    } else {
                        intentionsList
                    }
                }
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxxl)
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear { headerAppeared = true }
        .task { await viewModel.loadOpenIntentions() }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task { await viewModel.loadOpenIntentions() }
        }
        .sheet(item: $viewModel.reflectingIntention) { intention in
            reflectionSheet(for: intention)
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(spacing: 8) {
                Image(systemName: "flag.fill")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                Text("Intentions")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .textCase(.uppercase)
                    .kerning(1.2)
            }

            Text("Things you wanted to do")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            Text("Neuroline remembers what you hoped for and helps you follow through.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var intentionsList: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            ForEach(viewModel.openIntentions) { intention in
                intentionCard(intention)
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
    }

    private func intentionCard(_ intention: DetectedIntention) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.sm) {
                ThoughtTypeChip(type: .intention)
                Spacer()
                Text(timeLabel(for: intention))
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(
                        viewModel.isFollowUpDue(intention)
                            ? Color(red: 0.78, green: 0.36, blue: 0.36)
                            : NeurolineMemoryOS.Colors.textTertiary
                    )
                    .textCase(.uppercase)
                    .kerning(0.8)
            }

            Text(intention.intentionText)
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Text(viewModel.followUpPrompt(for: intention))
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.7))
                )

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                actionButton(title: "Reflect", systemImage: "sparkles") {
                    viewModel.beginReflection(for: intention)
                }

                actionButton(title: "Done", systemImage: "checkmark") {
                    Task { await viewModel.markCompleted(intention) }
                }

                actionButton(title: "Dismiss", systemImage: "xmark") {
                    Task { await viewModel.markDismissed(intention) }
                }
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(ThoughtTypeCardStyle.borderGradient(for: .intention), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .shadow(
            color: ThoughtTypeCardStyle.shadowColor(for: .intention),
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
    }

    private func actionButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.neurolineRounded(11, weight: .semibold))
                Text(title)
                    .font(NeurolineMemoryOS.Typography.caption())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08))
            .clipShape(Capsule())
        }
        .buttonStyle(MemoryButtonStyle())
    }

    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(ThoughtTypeCardStyle.typeTint(for: .intention))
        }
    }

    private var loadingState: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(NeurolineMemoryOS.Colors.neuralViolet)
            Text("Loading intentions…")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
    }

    private var emptyState: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "flag")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            Text("No open intentions yet")
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            Text("When you write things like “I want to…” or “I need to…”, they’ll show up here.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xxl)
        .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Text(message)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            Button("Try again") {
                Task { await viewModel.loadOpenIntentions() }
            }
            .buttonStyle(MemoryButtonStyle())
        }
        .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
    }

    private func reflectionSheet(for intention: DetectedIntention) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                Text(viewModel.followUpPrompt(for: intention))
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .lineSpacing(4)

                TextField(
                    "Write what happened…",
                    text: $viewModel.reflectionDraft,
                    axis: .vertical
                )
                .font(NeurolineMemoryOS.Typography.body())
                .lineLimit(4...10)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.75))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(NeurolineMemoryOS.Colors.border.opacity(0.35), lineWidth: 1)
                )

                Spacer()
            }
            .padding(NeurolineMemoryOS.Spacing.xl)
            .navigationTitle("Reflect on this")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.reflectingIntention = nil
                        viewModel.reflectionDraft = ""
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            if await viewModel.saveReflection() {
                                viewModel.reflectingIntention = nil
                            }
                        }
                    } label: {
                        if viewModel.isSavingReflection {
                            ProgressView()
                        } else {
                            Text("Save")
                        }
                    }
                    .disabled(
                        viewModel.isSavingReflection
                            || viewModel.reflectionDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func timeLabel(for intention: DetectedIntention) -> String {
        let days = viewModel.daysSinceMentioned(intention)
        if viewModel.isFollowUpDue(intention) {
            return "\(days)d ago"
        }
        return "In follow-up"
    }
}
