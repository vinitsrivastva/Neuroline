import SwiftUI

struct ScreenLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.neurolineRounded(10, weight: .semibold))
            .kerning(1.8)
            .textCase(.uppercase)
            .foregroundStyle(NeurolineTheme.Colors.textMuted)
    }
}

struct TopAppHeader: View {
    let title: String
    var privacyText: String = "Private"
    var trailingSystemImage: String?
    var trailingAction: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(.neurolineRounded(15, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
            Spacer()
            HStack(spacing: 10) {
                OnDeviceBadge(label: privacyText)
                if let trailingSystemImage, let trailingAction {
                    Button(action: trailingAction) {
                        Image(systemName: trailingSystemImage)
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            .frame(width: 28, height: 28)
                            .background(NeurolineTheme.Colors.surfaceInset)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

struct SoftCard<Content: View>: View {
    enum Tone {
        case white
        case tint
        case inset
    }

    let tone: Tone
    @ViewBuilder var content: Content

    init(tone: Tone = .white, @ViewBuilder content: () -> Content) {
        self.tone = tone
        self.content = content()
    }

    var body: some View {
        content
            .padding(NeurolineTheme.Spacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundStyle)
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous))
            .shadow(
                color: NeurolineTheme.Shadow.xs.color,
                radius: NeurolineTheme.Shadow.xs.radius,
                x: NeurolineTheme.Shadow.xs.x,
                y: NeurolineTheme.Shadow.xs.y
            )
    }

    @ViewBuilder
    private var backgroundStyle: some View {
        switch tone {
        case .white:
            NeurolineTheme.Colors.adaptiveSurface
        case .tint:
            NeurolineTheme.Gradients.tintCard
        case .inset:
            NeurolineTheme.Colors.adaptiveSurfaceInset
        }
    }

    private var borderColor: Color {
        switch tone {
        case .white, .inset:
            NeurolineTheme.Colors.adaptiveBorderSubtle
        case .tint:
            NeurolineTheme.Colors.primary.opacity(0.2)
        }
    }
}

struct LilacCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        SoftCard(tone: .tint) {
            content
        }
    }
}

struct TagChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.neurolineRounded(11, weight: .medium))
            .foregroundStyle(NeurolineTheme.Colors.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(NeurolineTheme.Colors.primary.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct WaveformView: View {
    var bars: Int = 30
    var isAnimating: Bool = true
    @State private var animate = false

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0 ..< bars, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(NeurolineTheme.Gradients.hero)
                    .frame(width: 3, height: barHeight(for: index))
                    .opacity(0.9)
                    .animation(
                        .easeInOut(duration: 1.2)
                        .repeatForever(autoreverses: true)
                        .delay(Double(index) * 0.055),
                        value: animate
                    )
            }
        }
        .frame(height: 64)
        .onAppear {
            animate = isAnimating
        }
        .onChange(of: isAnimating) { _, value in
            animate = value
        }
    }

    private func barHeight(for index: Int) -> CGFloat {
        let base = CGFloat((index % 6) + 2) * 7
        return animate ? base : max(10, base * 0.5)
    }
}

struct TimelineEntryView: View {
    let time: String
    let text: String
    let tag: String
    var footerText: String? = nil
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(NeurolineTheme.Gradients.hero)
                    .frame(width: 8, height: 8)
                    .shadow(color: NeurolineTheme.Shadow.glow.color, radius: 6)
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineTheme.Colors.primary.opacity(0.32),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 1)
                    .opacity(isLast ? 0 : 1)
            }
            .frame(width: 10)

            VStack(alignment: .leading, spacing: 4) {
                Text(time)
                    .font(.neurolineRounded(10, weight: .medium))
                    .textCase(.uppercase)
                    .kerning(1)
                    .foregroundStyle(NeurolineTheme.Colors.textFaint)
                Text(text)
                    .font(.neurolineRounded(14, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                    .lineSpacing(2)
                Text(tag)
                    .font(.neurolineRounded(11, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.75))
                if let footerText {
                    Text(footerText)
                        .font(.neurolineRounded(11, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                }
            }
            .padding(.bottom, 12)
        }
    }
}

struct MemoryRowView: View {
    let title: String

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(NeurolineTheme.Colors.accent)
                .frame(width: 6, height: 6)
            Text(title)
                .font(.neurolineRounded(13, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineTheme.Colors.surfaceInset)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xLarge, style: .continuous)
                .stroke(NeurolineTheme.Colors.borderSubtle.opacity(0.7), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xLarge, style: .continuous))
    }
}

enum NeurolineEmptyStateKind {
    case thoughts
    case memories
    case patterns
}

struct NeurolineEmptyStateView: View {
    let kind: NeurolineEmptyStateKind

    var body: some View {
        SoftCard(tone: .inset) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing here yet")
                    .font(.neurolineRounded(13, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                Text(message)
                    .font(.neurolineRounded(12, weight: .regular))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .lineSpacing(2)
            }
        }
    }

    private var message: String {
        switch kind {
        case .thoughts:
            return "Start by saying what's on your mind."
        case .memories:
            return "Your private timeline will grow here."
        case .patterns:
            return "Patterns appear as you capture more thoughts."
        }
    }
}

struct MicrophoneButton: View {
    var isActive: Bool = false
    var isDisabled: Bool = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(NeurolineTheme.Colors.accentGlow.opacity(isDisabled ? 0.12 : 0.28), lineWidth: 1)
                .frame(width: 86, height: 86)
                .scaleEffect(isActive ? (pulse ? 1.08 : 0.96) : 1.0)
                .opacity(isDisabled ? 0.25 : (isActive ? (pulse ? 0.8 : 0.2) : 0.4))

            Circle()
                .fill(NeurolineTheme.Gradients.hero)
                .frame(width: 64, height: 64)
                .shadow(
                    color: NeurolineTheme.Shadow.glow.color,
                    radius: NeurolineTheme.Shadow.glow.radius,
                    x: 0,
                    y: 0
                )
                .overlay {
                    Image(systemName: "mic.fill")
                        .font(.neurolineRounded(22, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .opacity(isDisabled ? 0.55 : 1.0)
        }
        .saturation(isDisabled ? 0.4 : 1.0)
        .onAppear {
            if isActive {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
        }
        .onChange(of: isActive) { _, value in
            if value {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            } else {
                pulse = false
            }
        }
    }
}

struct PagerDotsView: View {
    let count: Int
    let active: Int
    var onSelect: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0 ..< count, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(index == active ? NeurolineTheme.Colors.textPrimary : NeurolineTheme.Colors.borderStrong)
                    .frame(width: index == active ? 24 : 6, height: index == active ? 6 : 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelect?(index)
                    }
                    .animation(.timingCurve(0.16, 1, 0.3, 1, duration: NeurolineTheme.Motion.pager), value: active)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.white.opacity(0.7))
        .clipShape(Capsule())
    }
}

struct QuickCaptureButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.neurolineRounded(12, weight: .bold))
                Image(systemName: "mic.fill")
                    .font(.neurolineRounded(13, weight: .semibold))
            }
            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.white.opacity(0.92))
            .overlay(
                Capsule()
                    .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
            )
            .clipShape(Capsule())
            .shadow(
                color: NeurolineTheme.Shadow.xs.color,
                radius: NeurolineTheme.Shadow.xs.radius,
                x: NeurolineTheme.Shadow.xs.x,
                y: NeurolineTheme.Shadow.xs.y
            )
        }
        .buttonStyle(.plain)
    }
}
