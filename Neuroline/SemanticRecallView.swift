import SwiftUI

struct SemanticRecallView: View {
    private let linkedMemories = [
        "Sunday walk reflection",
        "Quiet morning · Mar 8",
        "Things I keep postponing"
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                ScreenLabel(text: "ASK NEUROLINE")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                    .padding(.bottom, 8)

                SoftCard(tone: .white) {
                    Text("\"When did I last feel really clear?\"")
                        .font(.neurolineRounded(13, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                }

                SoftCard(tone: .white) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        Text("Ask another memory...")
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        Spacer()
                        Image(systemName: "mic")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.75))
                    }
                }

                SoftCard(tone: .tint) {
                    (
                        Text("On ")
                            .font(.neurolineRounded(12, weight: .regular))
                        + Text("last Sunday")
                            .font(.neurolineRounded(12, weight: .bold))
                        + Text(", you wrote that you felt clearest after a long walk and a quiet morning to yourself...")
                            .font(.neurolineRounded(12, weight: .regular))
                    )
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
                    .lineSpacing(3)
                }

                Text("Linked memories")
                    .font(.neurolineRounded(11, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .padding(.top, 4)

                if linkedMemories.isEmpty {
                    NeurolineEmptyStateView(kind: .memories)
                } else {
                    VStack(spacing: 8) {
                        ForEach(linkedMemories, id: \.self) { memory in
                            MemoryRowView(title: memory)
                        }
                    }
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
    }
}
