import SwiftUI

/// Five-step memory seeding questionnaire shown after welcome setup, before paywall.
struct MemorySeedQuestionnaireView: View {
    let onComplete: () -> Void
    let onBackToWelcome: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var questionIndex = 0
    @State private var selections: [String?]
    @State private var showContent = false
    @State private var progressFill: CGFloat = 0

    private let questions = MemorySeedQuestionnaireDefinition.questions

    init(onComplete: @escaping () -> Void, onBackToWelcome: @escaping () -> Void) {
        self.onComplete = onComplete
        self.onBackToWelcome = onBackToWelcome
        _selections = State(initialValue: Array(repeating: nil, count: MemorySeedQuestionnaireDefinition.questions.count))
    }

    private var currentQuestion: MemorySeedQuestion {
        questions[questionIndex]
    }

    private var selectedOptionId: String? {
        selections[questionIndex]
    }

    private var canAdvance: Bool {
        selectedOptionId != nil
    }

    private var targetProgress: CGFloat {
        guard !questions.isEmpty else { return 0 }
        return CGFloat(questionIndex + 1) / CGFloat(questions.count)
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                progressHeader
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    .padding(.top, NeurolineMemoryOS.Spacing.lg)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                        questionHeader
                            .opacity(showContent ? 1 : 0)
                            .offset(y: showContent ? 0 : 14)
                            .animation(
                                reduceMotion
                                    ? .none
                                    : .spring(response: 0.6, dampingFraction: 0.82).delay(0.06),
                                value: showContent
                            )

                        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                            ForEach(Array(currentQuestion.options.enumerated()), id: \.element.id) { index, option in
                                MemorySeedOptionCard(
                                    option: option,
                                    isSelected: selectedOptionId == option.id
                                ) {
                                    select(option)
                                }
                                .opacity(showContent ? 1 : 0)
                                .offset(y: showContent ? 0 : 12)
                                .animation(
                                    reduceMotion
                                        ? .none
                                        : .spring(response: 0.55, dampingFraction: 0.82)
                                            .delay(0.12 + Double(index) * 0.05),
                                    value: showContent
                                )
                            }
                        }
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    .padding(.top, NeurolineMemoryOS.Spacing.lg)
                    .padding(.bottom, NeurolineMemoryOS.Spacing.xl)
                }

                footerNavigation
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
                    .opacity(showContent ? 1 : 0)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.82).delay(0.28),
                        value: showContent
                    )
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            animateQuestionIn()
        }
        .onChange(of: questionIndex) { _, _ in
            animateQuestionIn()
        }
    }

    // MARK: - Header

    private var progressHeader: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(NeurolineMemoryOS.Colors.borderSubtle.opacity(0.55))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.memoryBlue
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, proxy.size.width * progressFill))
            }
        }
        .frame(height: 4)
        .accessibilityLabel("Question \(questionIndex + 1) of \(questions.count)")
    }

    private var questionHeader: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Text("Question \(questionIndex + 1) of \(questions.count)")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                .textCase(.uppercase)
                .kerning(1.2)

            Text(currentQuestion.title)
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(currentQuestion.subtitle)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)
        }
    }

    // MARK: - Footer

    private var footerNavigation: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            MemorySeedNavButton(title: "← Back", style: .secondary) {
                goBack()
            }

            MemorySeedNavButton(
                title: questionIndex == questions.count - 1 ? "Finish →" : "Next →",
                style: .primary
            ) {
                goForward()
            }
            .opacity(canAdvance ? 1 : 0.45)
            .disabled(!canAdvance)
        }
    }

    // MARK: - Actions

    private func select(_ option: MemorySeedOption) {
        if !reduceMotion {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        selections[questionIndex] = option.id
    }

    private func goBack() {
        if questionIndex > 0 {
            withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                questionIndex -= 1
            }
        } else {
            onBackToWelcome()
        }
    }

    private func goForward() {
        guard canAdvance else { return }
        if questionIndex < questions.count - 1 {
            if !reduceMotion {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            withAnimation(reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle) {
                questionIndex += 1
            }
        } else {
            persistAnswersAndComplete()
        }
    }

    private func persistAnswersAndComplete() {
        let records: [MemorySeedAnswerRecord] = questions.enumerated().compactMap { index, question in
            guard let optionId = selections[index],
                  let option = question.options.first(where: { $0.id == optionId }) else {
                return nil
            }
            return MemorySeedAnswerRecord(
                questionId: question.id,
                optionId: option.id,
                categoryLabel: option.categoryLabel,
                text: option.text
            )
        }
        MemorySeedAnswersStore.save(records)
        if !reduceMotion {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        onComplete()
    }

    private func animateQuestionIn() {
        showContent = false
        if reduceMotion {
            progressFill = targetProgress
            showContent = true
        } else {
            progressFill = 0
            withAnimation(.easeOut(duration: 0.55)) {
                progressFill = targetProgress
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
                    showContent = true
                }
            }
        }
    }
}

// MARK: - Option card

private struct MemorySeedOptionCard: View {
    let option: MemorySeedOption
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                ZStack {
                    Circle()
                        .fill(option.iconTint.opacity(0.18))
                        .frame(width: 36, height: 36)
                    Image(systemName: option.iconSystemName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(option.iconTint)
                }

                Text(option.text)
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Text(option.categoryLabel)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.8))
                    .textCase(.uppercase)
                    .kerning(0.8)
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(
                        isSelected
                            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10)
                            : NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.65)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.65)
                            : NeurolineMemoryOS.Colors.neuralViolet.opacity(0.32),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel(option.text)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Nav buttons

private struct MemorySeedNavButton: View {
    enum Style { case primary, secondary }

    let title: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(style == .primary ? .white : NeurolineMemoryOS.Colors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(buttonBackground)
                .overlay(buttonOverlay)
                .clipShape(Capsule())
                .shadow(
                    color: style == .primary
                        ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.32)
                        : .clear,
                    radius: style == .primary ? 12 : 0,
                    x: 0,
                    y: style == .primary ? 4 : 0
                )
        }
        .buttonStyle(MemoryButtonStyle())
    }

    @ViewBuilder
    private var buttonBackground: some View {
        switch style {
        case .primary:
            NeurolineMemoryOS.Colors.neuralViolet
        case .secondary:
            NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.85)
        }
    }

    @ViewBuilder
    private var buttonOverlay: some View {
        Capsule()
            .strokeBorder(
                style == .primary
                    ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5)
                    : NeurolineMemoryOS.Colors.border,
                lineWidth: 1
            )
    }
}
