import SwiftUI

struct ReflectionView: View {
    @State private var revealBars = false
    private let barHeights: [CGFloat] = [0.40, 0.60, 0.45, 0.75, 0.55, 0.80, 0.65, 0.90]
    private let hasPatterns = true

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenLabel(text: "THIS MONTH")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)

                SoftCard(tone: .white) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Top theme")
                            .font(.neurolineRounded(10, weight: .semibold))
                            .kerning(1.2)
                            .textCase(.uppercase)
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        Text("Inner clarity")
                            .font(.neurolineRounded(21, weight: .bold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        Text("28 thoughts · 5 reflections")
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                    }
                }

                if hasPatterns {
                    SoftCard(tone: .tint) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recurring pattern")
                                .font(.neurolineRounded(10, weight: .semibold))
                                .kerning(1.2)
                                .textCase(.uppercase)
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            Text("\"You often feel most clear after walking or writing.\"")
                                .font(.neurolineRounded(13, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                                .lineSpacing(2)

                            HStack(alignment: .bottom, spacing: 3) {
                                ForEach(Array(barHeights.enumerated()), id: \.offset) { idx, value in
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    NeurolineTheme.Colors.primary.opacity(0.6),
                                                    NeurolineTheme.Colors.accent.opacity(0.4)
                                                ],
                                                startPoint: .bottom,
                                                endPoint: .top
                                            )
                                        )
                                        .frame(maxWidth: .infinity)
                                        .frame(height: revealBars ? (48 * value) : 2)
                                        .animation(.easeOut(duration: 0.45).delay(Double(idx) * 0.04), value: revealBars)
                                }
                            }
                            .frame(height: 48)
                        }
                    }
                } else {
                    NeurolineEmptyStateView(kind: .patterns)
                }

                SoftCard(tone: .white) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Reflect on this")
                                .font(.neurolineRounded(12, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Save as reflection")
                                .font(.neurolineRounded(11, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.7))
                    }
                }

                Text("\"I keep coming back to the same question: what do I actually want more time for?\"")
                    .font(.neurolineRounded(12, weight: .regular))
                    .foregroundStyle(NeurolineTheme.Colors.textFaint)
                    .italic()
                    .lineSpacing(3)
                    .padding(.top, 4)

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
        .onAppear {
            revealBars = true
        }
    }
}
