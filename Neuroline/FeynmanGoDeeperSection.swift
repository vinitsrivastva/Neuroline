import SwiftUI

struct FeynmanGoDeeperSection: View {
    let insight: MemoryInsight
    @ObservedObject var viewModel: ReflectionViewModel

    @State private var expandedQuestionId: String?
    @State private var draftAnswers: [String: String] = [:]
    @State private var savingQuestionId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
            header

            if viewModel.feynmanLoadingInsightIds.contains(insight.id) {
                loadingRow
            } else if let error = viewModel.feynmanErrorByInsightId[insight.id] {
                Text(error)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(Color.orange.opacity(0.9))
            } else if let questions = viewModel.feynmanQuestionsByInsightId[insight.id], !questions.isEmpty {
                questionList(questions)
            }
        }
        .padding(.top, NeurolineMemoryOS.Spacing.sm)
        .task(id: insight.id) {
            await viewModel.loadFeynmanQuestions(for: insight)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                Text("Guided Reflection")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Spacer()
            }
            Text("Go deeper into this memory")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
    }

    private var loadingRow: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                .tint(NeurolineMemoryOS.Colors.neuralViolet)
            Text("Preparing guided reflection…")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
        .padding(.vertical, 4)
    }

    private func questionList(_ questions: [FeynmanQuestion]) -> some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            ForEach(questions) { question in
                questionRow(question)
            }
        }
    }

    private func questionRow(_ question: FeynmanQuestion) -> some View {
        let isExpanded = expandedQuestionId == question.id
        let savedAnswer = viewModel.feynmanAnswer(for: insight.id, questionText: question.text)
        let isSaving = savingQuestionId == question.id

        return VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                    expandedQuestionId = isExpanded ? nil : question.id
                    if draftAnswers[question.id] == nil {
                        draftAnswers[question.id] = viewModel.feynmanAnswerText(
                            for: insight.id,
                            questionText: question.text
                        ) ?? ""
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: savedAnswer != nil ? "checkmark.circle.fill" : "circle")
                            .font(.neurolineRounded(14, weight: .semibold))
                            .foregroundStyle(
                                savedAnswer != nil
                                    ? NeurolineMemoryOS.Colors.memoryBlue
                                    : NeurolineMemoryOS.Colors.textTertiary
                            )
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 6) {
                            categoryChip(question.category)

                            Text(question.text)
                                .font(NeurolineMemoryOS.Typography.body())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.neurolineRounded(11, weight: .semibold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            .padding(.top, 3)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(NeurolineMemoryOS.Colors.surfaceTinted.opacity(isExpanded ? 0.9 : 0.65))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(
                            NeurolineMemoryOS.Colors.border.opacity(isExpanded ? 0.45 : 0.25),
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(.plain)

            if isExpanded {
                answerEditor(for: question, savedAnswer: savedAnswer, isSaving: isSaving)
            }
        }
    }

    private func categoryChip(_ category: GuidedReflectionCategory) -> some View {
        Text(category.displayName)
            .font(NeurolineMemoryOS.Typography.micro())
            .foregroundStyle(categoryColor(category))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(categoryColor(category).opacity(0.10))
            .clipShape(Capsule())
    }

    private func categoryColor(_ category: GuidedReflectionCategory) -> Color {
        switch category {
        case .clarify: return NeurolineMemoryOS.Colors.memoryBlue
        case .emotion: return NeurolineMemoryOS.Colors.neuralViolet
        case .assumption: return Color(red: 0.78, green: 0.55, blue: 0.28)
        case .reframe: return Color(red: 0.35, green: 0.68, blue: 0.58)
        case .action: return Color(red: 0.42, green: 0.58, blue: 0.88)
        }
    }

    @ViewBuilder
    private func answerEditor(
        for question: FeynmanQuestion,
        savedAnswer: FeynmanAnswerRecord?,
        isSaving: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            if savedAnswer != nil {
                Text("Saved to your memories")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
            }

            TextField(
                "Write your answer…",
                text: binding(for: question.id),
                axis: .vertical
            )
            .font(NeurolineMemoryOS.Typography.body())
            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            .lineLimit(3...8)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                    .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border.opacity(0.35), lineWidth: 1)
            )

            Button {
                Task { await saveAnswer(for: question) }
            } label: {
                HStack(spacing: 6) {
                    if isSaving {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(savedAnswer != nil ? "Update answer" : "Save answer")
                        .font(NeurolineMemoryOS.Typography.caption())
                }
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08))
                .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(isSaving || (draftAnswers[question.id]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true))
        }
        .padding(.leading, 4)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func binding(for questionId: String) -> Binding<String> {
        Binding(
            get: { draftAnswers[questionId] ?? "" },
            set: { draftAnswers[questionId] = $0 }
        )
    }

    private func saveAnswer(for question: FeynmanQuestion) async {
        let text = draftAnswers[question.id] ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        savingQuestionId = question.id
        defer { savingQuestionId = nil }

        let saved = await viewModel.saveFeynmanAnswer(
            insight: insight,
            question: question,
            answerText: text
        )
        if saved {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                expandedQuestionId = nil
            }
        }
    }
}
