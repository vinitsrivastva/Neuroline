import SwiftUI

struct OnboardingView: View {
    @AppStorage(OnboardingStateStore.key) private var hasCompletedOnboarding = false
    @State private var step = 0

    let onFinish: () -> Void

    private let pages: [(title: String, body: String)] = [
        ("Your private memory space", "Capture thoughts by voice or text. Neuroline keeps them organized on this device."),
        ("Ask your memory", "Recall finds related thoughts by meaning, not just exact words."),
        ("Local by design", "Voice transcription, memory search, and reflections run on-device. No account required.")
    ]

    var body: some View {
        ZStack {
            NeurolineTheme.Colors.appBackground.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Spacer()
                    Button("Skip") {
                        complete()
                    }
                    .buttonStyle(.plain)
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                }

                Spacer(minLength: 12)
                ScreenLabel(text: "WELCOME")
                SoftCard(tone: .white) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(pages[step].title)
                            .font(.neurolineRounded(24, weight: .bold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        Text(pages[step].body)
                            .font(.neurolineRounded(13, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                            .lineSpacing(3)
                        OnDeviceBadge()
                            .padding(.top, 4)
                    }
                }
                PagerDotsView(count: pages.count, active: step) { index in
                    step = index
                }
                .frame(maxWidth: .infinity)

                Button(step == pages.count - 1 ? "Start capturing" : "Continue") {
                    if step < pages.count - 1 {
                        withAnimation(.easeInOut(duration: 0.25)) { step += 1 }
                    } else {
                        complete()
                    }
                }
                .buttonStyle(.plain)
                .font(.neurolineRounded(14, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(NeurolineTheme.Colors.surfaceInset)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Spacer()
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
            .padding(.top, NeurolineTheme.Spacing.screenTop)
            .padding(.bottom, 30)
        }
    }

    private func complete() {
        hasCompletedOnboarding = true
        onFinish()
    }
}
