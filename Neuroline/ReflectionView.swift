import SwiftUI

struct ReflectionView: View {
    @StateObject private var viewModel = ReflectionViewModel()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenLabel(text: "THIS MONTH")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                OnDeviceBadge()

                HStack {
                    Text("Reflections from your recent thoughts")
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                    Spacer()
                    Button {
                        Task { await viewModel.refreshInsights() }
                    } label: {
                        Text("Refresh insights")
                            .font(.neurolineRounded(11, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.primary)
                    }
                    .buttonStyle(.plain)
                }

                if (viewModel.isLoading || viewModel.isGenerating) && viewModel.insights.isEmpty && viewModel.pendingMemoryBuild == nil {
                    SoftCard(tone: .white) {
                        ProgressView("Preparing your reflections...")
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                    }
                } else if let errorMessage = viewModel.errorMessage {
                    SoftCard(tone: .white) {
                        Text(errorMessage)
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                    }
                } else if let pending = viewModel.pendingMemoryBuild {
                    SoftCard(tone: .tint) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Memory")
                                .font(.neurolineRounded(10, weight: .semibold))
                                .kerning(1.2)
                                .textCase(.uppercase)
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            Text(pending.title)
                                .font(.neurolineRounded(20, weight: .bold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text(pending.summary)
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                                .lineSpacing(2)
                            Text(pending.prompt)
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                .italic()
                                .lineSpacing(2)
                        }
                    }
                } else if viewModel.insights.isEmpty, !viewModel.hasEnoughData {
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Your patterns will appear here.")
                                .font(.neurolineRounded(18, weight: .bold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Capture a few more thoughts and Neuroline will help you notice what keeps coming back.")
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                                .lineSpacing(2)
                        }
                    }
                } else {
                    ForEach(Array(viewModel.insights.prefix(4).enumerated()), id: \.element.id) { index, insight in
                        SoftCard(tone: index == 1 ? .tint : .white) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(insightLabel(insight.insightType))
                                    .font(.neurolineRounded(10, weight: .semibold))
                                    .kerning(1.2)
                                    .textCase(.uppercase)
                                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                Text(insight.title)
                                    .font(.neurolineRounded(20, weight: .bold))
                                    .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                                Text(insight.summary)
                                    .font(.neurolineRounded(12, weight: .medium))
                                    .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                                    .lineSpacing(2)
                                if insight.evidenceThoughtIds.count > 0 {
                                    Text("Based on \(insight.evidenceThoughtIds.count) thought\(insight.evidenceThoughtIds.count == 1 ? "" : "s")")
                                        .font(.neurolineRounded(11, weight: .regular))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
        .task {
            #if DEBUG
            print("🪞 ReflectionView appeared")
            #endif
            await viewModel.loadInsights()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                await viewModel.refreshInsights()
            }
        }
    }

    private func insightLabel(_ type: MemoryInsightType) -> String {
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
