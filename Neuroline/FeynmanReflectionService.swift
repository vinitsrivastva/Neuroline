import Foundation

final class FeynmanReflectionService {
    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let feynmanRepository: FeynmanReflectionRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    private let primaryProvider: FeynmanQuestionProvider
    private let fallbackProvider: FeynmanQuestionProvider

    init(
        thoughtRepository: ThoughtRepository,
        memoryLinkRepository: MemoryLinkRepository,
        feynmanRepository: FeynmanReflectionRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine,
        primaryProvider: FeynmanQuestionProvider = AppleFoundationFeynmanQuestionProvider(),
        fallbackProvider: FeynmanQuestionProvider = TemplateFeynmanQuestionProvider()
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.feynmanRepository = feynmanRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
        self.primaryProvider = primaryProvider
        self.fallbackProvider = fallbackProvider
    }

    func loadQuestions(for insight: MemoryInsight) async throws -> [FeynmanQuestion] {
        if let cached = try await feynmanRepository.fetchQuestions(forInsightId: insight.id),
           FeynmanQuestionValidation.isCompleteSet(cached) {
            return cached
        }
        return try await generateAndStoreQuestions(for: insight)
    }

    func loadAnswers(for insightId: String) async throws -> [FeynmanAnswerRecord] {
        try await feynmanRepository.fetchAnswers(forInsightId: insightId)
    }

    func saveAnswer(
        insight: MemoryInsight,
        question: FeynmanQuestion,
        answerText: String
    ) async throws -> Thought {
        let trimmed = answerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FeynmanReflectionError.emptyAnswer
        }

        let content = Self.formattedAnswerContent(question: question.text, answer: trimmed)
        let existingAnswers = try await feynmanRepository.fetchAnswers(forInsightId: insight.id)
        let existing = existingAnswers.first { $0.questionText == question.text }

        let savedThought: Thought
        if let existing {
            savedThought = try await thoughtRepository.updateThought(
                id: existing.answerThoughtId,
                content: content,
                type: .reflection,
                tags: ["guided-reflection", "go-deeper"]
            )
        } else {
            savedThought = try await thoughtRepository.createThought(
                content: content,
                source: .text,
                type: .reflection,
                tags: ["guided-reflection", "go-deeper"],
                summary: insight.title,
                voiceNote: nil,
                attachment: nil
            )

            let linkTargets = insight.evidenceThoughtIds.prefix(3)
            if !linkTargets.isEmpty {
                let now = Date()
                let links = linkTargets.map { targetId in
                    MemoryLink(
                        id: UUID().uuidString,
                        sourceThoughtId: savedThought.id,
                        targetThoughtId: targetId,
                        reason: "guided reflection",
                        confidence: 0.85,
                        createdAt: now
                    )
                }
                try await memoryLinkRepository.createLinks(links)
            }
        }

        let record = FeynmanAnswerRecord(
            id: existing?.id ?? UUID().uuidString,
            insightId: insight.id,
            questionText: question.text,
            answerThoughtId: savedThought.id,
            createdAt: Date()
        )
        try await feynmanRepository.saveAnswer(record)

        thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: savedThought.id)

        return savedThought
    }

    private func generateAndStoreQuestions(for insight: MemoryInsight) async throws -> [FeynmanQuestion] {
        let input = try await buildInput(for: insight)
        let questions: [FeynmanQuestion]
        let providerName: String

        do {
            let generated = try await primaryProvider.generateQuestions(from: input)
            guard FeynmanQuestionValidation.isValid(generated) else {
                throw ReflectionProviderError.malformedOutput("feynman_primary_invalid_count")
            }
            questions = FeynmanQuestionValidation.sanitize(generated)
            providerName = primaryProvider.providerName
            #if DEBUG
            print("[GuidedReflection] provider=\(providerName) questionCount=\(questions.count)")
            #endif
        } catch {
            #if DEBUG
            print("[GuidedReflection] primary_failed=\(error) falling_back=template")
            #endif
            let generated = try await fallbackProvider.generateQuestions(from: input)
            questions = FeynmanQuestionValidation.sanitize(generated)
            providerName = fallbackProvider.providerName
        }

        guard FeynmanQuestionValidation.isValid(questions) else {
            throw FeynmanReflectionError.questionGenerationFailed
        }

        try await feynmanRepository.saveQuestions(questions, insightId: insight.id, providerName: providerName)
        return questions
    }

    func answerTexts(for insightId: String) async throws -> [String: String] {
        let answers = try await feynmanRepository.fetchAnswers(forInsightId: insightId)
        guard !answers.isEmpty else { return [:] }

        let thoughtIds = answers.map(\.answerThoughtId)
        let thoughts = try await thoughtRepository.fetchThoughts(ids: thoughtIds)
        let thoughtsById = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0.content) })

        var texts: [String: String] = [:]
        for answer in answers {
            guard let content = thoughtsById[answer.answerThoughtId] else { continue }
            texts[answer.questionText] = Self.extractAnswerText(from: content, questionText: answer.questionText)
        }
        return texts
    }

    private static func formattedAnswerContent(question: String, answer: String) -> String {
        """
        \(question)

        \(answer)
        """
    }

    private static func extractAnswerText(from content: String, questionText: String) -> String {
        let prefix = formattedAnswerContent(question: questionText, answer: "")
        if content.hasPrefix(prefix) {
            return String(content.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func buildInput(for insight: MemoryInsight) async throws -> FeynmanReflectionInput {
        let evidenceThoughts = try await thoughtRepository.fetchThoughts(ids: insight.evidenceThoughtIds)
        let memoryText = evidenceThoughts
            .map(\.content)
            .joined(separator: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var relatedTexts: [String] = []
        for thought in evidenceThoughts.prefix(2) {
            let linked = try await memoryLinkRepository.fetchLinkedThoughts(for: thought.id)
            for linkedThought in linked.prefix(2) where !insight.evidenceThoughtIds.contains(linkedThought.id) {
                relatedTexts.append(linkedThought.content)
            }
        }

        let reflectionText = insight.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackMemory = reflectionText.isEmpty ? insight.title : reflectionText

        return FeynmanReflectionInput(
            memoryText: memoryText.isEmpty ? fallbackMemory : memoryText,
            reflectionText: reflectionText.isEmpty ? insight.title : reflectionText,
            relatedMemoryTexts: Array(relatedTexts.prefix(3))
        )
    }
}

enum FeynmanReflectionError: LocalizedError {
    case emptyAnswer
    case questionGenerationFailed

    var errorDescription: String? {
        switch self {
        case .emptyAnswer:
            return "Write a short answer before saving."
        case .questionGenerationFailed:
            return "Couldn't prepare follow-up questions right now."
        }
    }
}
