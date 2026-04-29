import Foundation

final class LlamaReflectionSummaryService: ReflectionSummaryService {
    private let generationService: LocalGenerationService
    private let fallback: ReflectionSummaryService

    init(
        generationService: LocalGenerationService,
        fallback: ReflectionSummaryService = RuleBasedReflectionSummaryService()
    ) {
        self.generationService = generationService
        self.fallback = fallback
    }

    private enum ParseFailure: String {
        case extractionFailed = "JSON extraction failed"
        case parseFailed = "JSON parse failed"
        case validationFailed = "validation failed"
    }

    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) async throws -> MemoryInsightDraft {
        let evidence = buildShortEvidenceBullets(from: evidenceThoughts)
        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeatedWords = repeatedWords(in: evidenceThoughts)
        let theme = ReflectionThemeResolver.resolveTheme(
            evidenceThoughts: evidenceThoughts,
            tags: tags,
            repeatedWords: repeatedWords
        )
        let themeHints = ReflectionThemeResolver.themeHints(
            evidenceThoughts: evidenceThoughts,
            tags: tags,
            repeatedWords: repeatedWords
        )
        let prompt = """
        Return only JSON. No markdown. No explanation.

        Format:
        {"title":"short title","summary":"short summary"}

        Rules:
        - Use the theme hints and evidence.
        - Be specific.
        - Do not say "thought", "theme", "pattern", or "linked memories" unless necessary.
        - Do not use ellipses.
        - Do not list raw tags.
        - Do not mention models, embeddings, vectors, clusters, or scores.
        - No diagnosis.
        - No advice.
        - Title max 8 words.
        - Summary max 28 words.

        Theme hints:
        \(themeHints.joined(separator: ", "))

        Draft title:
        \(draftTitle)

        Draft summary:
        \(draftSummary)

        Evidence:
        \(evidence)

        JSON:
        """

        #if DEBUG
        print("🪞 Reflection refine attempt type=\(type.rawValue)")
        print("🪞 Reflection evidence thought count: \(evidenceThoughts.count)")
        print("🪞 Reflection prompt character count: \(prompt.count)")
        print("🪞 Reflection generation engine modelIdentifier: \(generationService.modelIdentifier)")
        #endif

        do {
            #if DEBUG
            print("🪞 Reflection generation attempted: true")
            #endif
            try await generationService.prepare()
            let response = try await generationService.generate(
                prompt: prompt,
                maxTokens: 120,
                temperature: 0.2
            )
            #if DEBUG
            print("🪞 Reflection generation output length: \(response.count)")
            let preview = response
                .replacingOccurrences(of: "\n", with: " ")
                .prefix(300)
            print("🪞 Reflection raw output preview: \(preview)")
            #endif
            if let parsed = try await parseOrRepair(
                raw: response,
                type: type,
                draftTitle: draftTitle,
                draftSummary: draftSummary,
                evidenceThoughts: evidenceThoughts,
                theme: theme
            ) {
                #if DEBUG
                let usedLlama = parsed.engine == .llamaLocal
                print("🪞 Reflection summary engine: \(parsed.engine.rawValue)")
                print("🪞 Reflection SmolLM2 used: \(usedLlama)")
                print("🪞 Reflection fallback used: \(!usedLlama)")
                #endif
                return parsed
            }
            #if DEBUG
            print("🪞 Reflection fallback reason: JSON parse failed")
            print("🪞 Reflection summary engine: rule-based")
            print("🪞 Reflection SmolLM2 used: false")
            print("🪞 Reflection fallback used: true")
            #endif
            return try await fallback.refineInsight(type: type, draftTitle: draftTitle, draftSummary: draftSummary, evidenceThoughts: evidenceThoughts)
        } catch {
            #if DEBUG
            print("🪞 Reflection generation attempted: true")
            print("🪞 Reflection fallback reason: \(fallbackReason(from: error))")
            print("🪞 Reflection summary engine: rule-based")
            print("🪞 Reflection SmolLM2 used: false")
            print("🪞 Reflection fallback used: true")
            #endif
            return try await fallback.refineInsight(type: type, draftTitle: draftTitle, draftSummary: draftSummary, evidenceThoughts: evidenceThoughts)
        }
    }

    private func parseOrRepair(
        raw: String,
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought],
        theme: ReflectionTheme
    ) async throws -> MemoryInsightDraft? {
        let firstAttempt = parse(raw, type: type, theme: theme)
        if let parsed = firstAttempt.result {
            return parsed
        }

        let repairPrompt = """
        Convert this into valid JSON only.

        Required format:
        {"title":"...","summary":"..."}

        Rules:
        - No markdown.
        - No explanation.
        - No ellipses.
        - title max 8 words
        - summary max 28 words

        Text:
        \(String(raw.prefix(500)))

        JSON:
        """

        let repaired = try await generationService.generate(
            prompt: repairPrompt,
            maxTokens: 80,
            temperature: 0.1
        )
        #if DEBUG
        print("🪞 Reflection repair output length: \(repaired.count)")
        #endif
        let repairedAttempt = parse(repaired, type: type, theme: theme)
        if let parsed = repairedAttempt.result {
            #if DEBUG
            print("🪞 Reflection JSON repair succeeded")
            #endif
            return parsed
        }

        #if DEBUG
        let reason = (repairedAttempt.failure ?? firstAttempt.failure)?.rawValue ?? ParseFailure.parseFailed.rawValue
        print("🪞 Reflection fallback reason: \(reason)")
        print("🪞 Reflection detected theme: \(theme.rawValue)")
        print("🪞 Reflection final title: \(draftTitle)")
        print("🪞 Reflection final insight type: \(type.rawValue)")
        #endif
        let fallbackDraft = fallbackFromThemeOrDraft(
            type: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            evidenceThoughts: evidenceThoughts
        )
        return fallbackDraft
    }

    private struct ParseAttempt {
        let result: MemoryInsightDraft?
        let failure: ParseFailure?

        static func success(_ draft: MemoryInsightDraft) -> ParseAttempt {
            ParseAttempt(result: draft, failure: nil)
        }

        static func failure(_ reason: ParseFailure) -> ParseAttempt {
            ParseAttempt(result: nil, failure: reason)
        }
    }

    private func parse(_ raw: String, type: MemoryInsightType, theme: ReflectionTheme) -> ParseAttempt {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw) else {
            #if DEBUG
            print("🪞 Reflection JSON extraction success: false")
            print("🪞 Reflection JSON parse success: false")
            print("🪞 Reflection validation success: false")
            #endif
            return .failure(.extractionFailed)
        }
        #if DEBUG
        print("🪞 Reflection JSON extraction success: true")
        #endif
        guard let data = extracted.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(ReflectionSummaryResponse.self, from: data) else {
            #if DEBUG
            print("🪞 Reflection JSON parse success: false")
            print("🪞 Reflection validation success: false")
            #endif
            return .failure(.parseFailed)
        }
        let finalTitle = ReflectionInsightValidator.cleanTitle(decoded.title)
        let finalSummary = ReflectionInsightValidator.cleanSummary(decoded.summary)
        #if DEBUG
        print("🪞 Reflection JSON parse success: true")
        #endif
        let titleValid = ReflectionInsightValidator.isValidTitle(finalTitle, summary: finalSummary, type: type) && finalTitle.split(separator: " ").count <= 8
        let summaryValid = ReflectionInsightValidator.isValidSummary(finalSummary, type: type) && finalSummary.split(separator: " ").count <= 28
        let qualityValid = titleValid && summaryValid
        #if DEBUG
        print("🪞 Reflection validation success: \(qualityValid)")
        print("🪞 Reflection quality validation success: \(qualityValid)")
        #endif
        guard qualityValid else {
            #if DEBUG
            print("🪞 Reflection fallback reason: validation failed")
            #endif
            return .failure(.validationFailed)
        }
        #if DEBUG
        print("🪞 Reflection detected theme: \(theme.rawValue)")
        print("🪞 Reflection final title: \(finalTitle)")
        print("🪞 Reflection final summary preview: \(String(finalSummary.prefix(120)))")
        #endif
        return .success(MemoryInsightDraft(title: finalTitle, summary: finalSummary, engine: .llamaLocal))
    }

    private func buildShortEvidenceBullets(from thoughts: [Thought]) -> String {
        thoughts.prefix(3).map { thought in
            let short = thought.content
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            return "- \(String(short.prefix(160)))"
        }.joined(separator: "\n")
    }

    private func repeatedWords(in thoughts: [Thought]) -> [String] {
        let stopWords: Set<String> = [
            "the", "and", "is", "to", "i", "a", "of", "for", "in", "it", "this", "that", "have", "been", "am", "are", "was", "were", "my", "me", "with", "on", "at", "from", "as", "by", "or", "but", "so", "just", "really", "very", "your"
        ]
        var counts: [String: Int] = [:]
        for thought in thoughts {
            let words = thought.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            for word in words where word.count >= 3 && !stopWords.contains(word) {
                counts[word, default: 0] += 1
            }
        }
        return counts.filter { $0.value >= 2 }.sorted { $0.value > $1.value }.prefix(4).map(\.key)
    }

    private func fallbackFromThemeOrDraft(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) -> MemoryInsightDraft {
        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeatedWords = repeatedWords(in: evidenceThoughts)
        let theme = ReflectionThemeResolver.resolveTheme(
            evidenceThoughts: evidenceThoughts,
            tags: tags,
            repeatedWords: repeatedWords
        )
        let fallback = ReflectionTitleBuilder.fallbackForTheme(theme)
        let fallbackSummaryValid = ReflectionInsightValidator.isValidSummary(fallback.summary, type: type)
        let fallbackTitleValid = ReflectionInsightValidator.isValidTitle(fallback.title, summary: fallback.summary, type: type)
        if fallbackTitleValid && fallbackSummaryValid {
            #if DEBUG
            print("🪞 Reflection quality fallback reason: model output too generic")
            print("🪞 Reflection detected theme: \(theme.rawValue)")
            print("🪞 Reflection final title: \(fallback.title)")
            print("🪞 Reflection final summary preview: \(String(fallback.summary.prefix(120)))")
            #endif
            return MemoryInsightDraft(title: fallback.title, summary: fallback.summary, engine: .ruleBased)
        }
        return MemoryInsightDraft(title: draftTitle, summary: draftSummary, engine: .ruleBased)
    }

    private func fallbackReason(from error: Error) -> String {
        if let generationError = error as? LocalGenerationError {
            switch generationError {
            case .modelMissing:
                return "model missing"
            case .modelLoadFailed:
                return "model load failed"
            case .modelNotReady:
                return "model not ready"
            case .promptTooLong:
                return "prompt too long"
            case .generationFailed:
                return "bridge generate failed"
            case .emptyOutput:
                return "empty output"
            }
        }
        return error.localizedDescription
    }
}
