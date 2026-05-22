import SwiftUI

// MARK: - Preview content from the user's memories (no schema changes)

enum ProUpsellPreviewProvider {
    static func loadPreviewInsight() async -> MemoryInsight {
        let insightRepository = AppServices.shared.memoryInsightRepository
        let thoughtRepository = AppServices.shared.thoughtRepository

        if let insights = try? await insightRepository.fetchRecentInsights(limit: 1),
           let insight = insights.first {
            return insight
        }

        if let thoughts = try? await thoughtRepository.fetchRecentThoughts(limit: 6),
           let synthesized = synthesizePreview(from: thoughts) {
            return synthesized
        }

        return fallbackInsight
    }

    private static func synthesizePreview(from thoughts: [Thought]) -> MemoryInsight? {
        guard let primary = thoughts.first else { return nil }
        let title = previewTitle(from: primary.content)
        let summary = previewSummary(from: thoughts)
        return MemoryInsight(
            id: "pro-upsell-preview",
            insightType: .recurringPattern,
            title: title,
            summary: summary,
            evidenceThoughtIds: thoughts.prefix(4).map(\.id),
            confidence: 0.75,
            createdAt: primary.createdAt
        )
    }

    private static func previewTitle(from content: String) -> String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "A pattern is forming" }
        let sentence = trimmed.split(whereSeparator: { ".!?\n".contains($0) }).first.map(String.init) ?? trimmed
        let words = sentence.split(separator: " ")
        if words.count <= 8 { return sentence }
        return words.prefix(8).joined(separator: " ") + "…"
    }

    private static func previewSummary(from thoughts: [Thought]) -> String {
        let snippets = thoughts.prefix(3).map { thought in
            let text = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count > 90 else { return text }
            return String(text.prefix(90)) + "…"
        }
        return snippets.joined(separator: " ")
    }

    private static var fallbackInsight: MemoryInsight {
        MemoryInsight(
            id: "pro-upsell-fallback",
            insightType: .recurringPattern,
            title: "What keeps returning for you",
            summary: "Your saved thoughts are starting to connect across time — a longer reflection is ready to surface.",
            evidenceThoughtIds: [],
            confidence: 0.5,
            createdAt: Date()
        )
    }
}

// MARK: - Upsell hero: blurred locked reflection + value lines

struct ProUpsellHeroSection: View {
    let insight: MemoryInsight
    let appeared: Bool
    let reduceMotion: Bool

    private let valueLines = [
        "See patterns across 3+ months",
        "Unlimited reflections, refreshed daily",
        "Ask your memory anything, anytime"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.xl) {
            LockedReflectionPreviewCard(insight: insight)

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                ForEach(valueLines, id: \.self) { line in
                    Text(line)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, NeurolineMemoryOS.Spacing.md)
        .padding(.bottom, NeurolineMemoryOS.Spacing.lg)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 16)
        .animation(reduceMotion ? .none : .spring(response: 0.68, dampingFraction: 0.84), value: appeared)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Your next pattern is waiting. \(valueLines.joined(separator: ". "))")
    }
}

// MARK: - Blurred reflection card preview

struct LockedReflectionPreviewCard: View {
    let insight: MemoryInsight

    var body: some View {
        ZStack {
            ReflectionInsightCard(
                insight: insight,
                variant: .primary,
                showBasedOnLabel: false
            )
            .blur(radius: 6)
            .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12),
                            NeurolineMemoryOS.Colors.canvas.opacity(0.55)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: "lock.fill")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))

                Text("Your next pattern is waiting")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
        }
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.22), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Locked reflection preview. Your next pattern is waiting.")
    }
}
