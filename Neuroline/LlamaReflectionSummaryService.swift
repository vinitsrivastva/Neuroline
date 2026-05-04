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
        if await MainActor.run(body: { RemoteConfigService.shared.config.killReflectionGeneration }) {
            CrashReportingService.shared.log("reflection_generation_killed_remote")
            return try await fallback.refineInsight(
                type: type,
                draftTitle: draftTitle,
                draftSummary: draftSummary,
                evidenceThoughts: evidenceThoughts
            )
        }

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
        You summarize one gentle reflection insight for a private offline memory notebook.
        Use only the evidence memories below — do not invent details, names, places, or scenes.
        Return one JSON object and nothing outside it: no Markdown, code fences, or commentary before/after.

        Required top-level keys only (strings): "title", "summary", "typeLabel". Never nest inside "memory", "reflection", or similar wrappers.

        Output shape (conceptual — write your own real words, never copy instructional text):
        - title — max 8 words, specific to the memories
        - summary — ONE sentence, max about 28 words, calm descriptive tone (not advice, not judgment)
        - typeLabel — one label from this fixed list ONLY:
          Recurring pattern | Connected thread | Unfinished loop | Top theme | Gentle signal

        Do not repeat these instructions verbatim in any field.
        Do not diagnose, moralize, or say "you should".
        Do not mention embeddings, vectors, clustering, scoring, AI, or models.

        Prefer concrete wording over placeholders.

        \(themeHints.isEmpty ? "" : "Themes to lean on:\n\(themeHints.joined(separator: ", "))\n")

        Starter draft title (editable):
        \(draftTitle)

        Starter draft summary (editable):
        \(draftSummary)

        Memories:
        \(evidence)

        JSON object:
        """

        #if DEBUG
        let genEngineLabel = ReflectionPipelineDebugLogging.reflectionGenerationEngineLabel(modelIdentifier: generationService.modelIdentifier)
        print("[Reflection] Reflection refine attempt type=\(type.rawValue)")
        print("[Reflection] Reflection evidence thought count: \(evidenceThoughts.count)")
        print("[Reflection] Reflection prompt character count: \(prompt.count)")
        print("[Reflection] Reflection generation raw model identifier (DEBUG): \(generationService.modelIdentifier)")
        print("[Reflection] Reflection generation engine: \(genEngineLabel)")
        print("🪞 Reflection refine attempt type=\(type.rawValue)")
        print("🪞 Reflection evidence thought count: \(evidenceThoughts.count)")
        print("🪞 Reflection prompt character count: \(prompt.count)")
        print("🪞 Reflection generation engine modelIdentifier: \(generationService.modelIdentifier)")
        #endif

        do {
            #if DEBUG
            print("[Reflection] Reflection generation attempted: true")
            print("🪞 Reflection generation attempted: true")
            #endif
            try await generationService.prepare()
            let response = try await generationService.generate(
                prompt: prompt,
                maxTokens: 280,
                temperature: 0.2
            )
            #if DEBUG
            let previewNorm = ReflectionPipelineDebugLogging.safePreview(response, maxLength: 120)
            print("[Reflection] Reflection generation output length: \(response.count)")
            print("[Reflection] Reflection raw output preview: \(previewNorm)")
            print("🪞 Reflection generation output length: \(response.count)")
            print("🪞 Reflection raw output preview: \(ReflectionPipelineDebugLogging.safePreview(response, maxLength: 120))")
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
                print("[Reflection] Reflection generation succeeded: \(usedLlama) (accepted model JSON)")
                print("[Reflection] Reflection fallback used: \(!usedLlama)")
                print("[Reflection] Reflection summary engine resolved: \(parsed.engine.rawValue)")
                print("🪞 Reflection summary engine: \(parsed.engine.rawValue)")
                print("🪞 Reflection SmolLM2 used: \(usedLlama)")
                print("🪞 Reflection fallback used: \(!usedLlama)")
                #endif
                return parsed
            }
            #if DEBUG
            print("[Reflection] Reflection fallback reason: parseOrRepair exhausted without accepting model JSON")
            print("[Reflection] Reflection fallback used (after generate): true")
            print("[Reflection] Reflection summary engine handing off to: rule-based refinement")
            print("🪞 Reflection fallback reason: JSON parse failed")
            print("🪞 Reflection summary engine: rule-based")
            print("🪞 Reflection SmolLM2 used: false")
            print("🪞 Reflection fallback used: true")
            #endif
            return try await fallback.refineInsight(type: type, draftTitle: draftTitle, draftSummary: draftSummary, evidenceThoughts: evidenceThoughts)
        } catch {
            #if DEBUG
            print("[Reflection] Reflection generation attempted: true")
            print("[Reflection] Reflection fallback reason: \(fallbackReason(from: error))")
            print("[Reflection] Reflection fallback used: true")
            print("[Reflection] Reflection summary engine handing off to: rule-based refinement")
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
            let firstAttempt = parse(raw, type: type, theme: theme, evidenceThoughts: evidenceThoughts)
        if let parsed = firstAttempt.result {
            return parsed
        }

        let repairPrompt = """
        Convert this into valid JSON only.

        Required format (flat object, strings only):
        {"title":"...","summary":"...","typeLabel":"..."}

        Put title, summary, and typeLabel at the root — not inside "memory" or nested objects.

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
            maxTokens: 160,
            temperature: 0.1
        )
        #if DEBUG
        print("🪞 Reflection repair output length: \(repaired.count)")
        #endif
        let repairedAttempt = parse(repaired, type: type, theme: theme, evidenceThoughts: evidenceThoughts)
        if let parsed = repairedAttempt.result {
            #if DEBUG
            print("[Reflection] Reflection JSON repair succeeded: true")
            print("🪞 Reflection JSON repair succeeded")
            #endif
            return parsed
        }

        #if DEBUG
        let reason = (repairedAttempt.failure ?? firstAttempt.failure)?.rawValue ?? ParseFailure.parseFailed.rawValue
        print("[Reflection] Reflection JSON repair succeeded: false")
        print("[Reflection] Reflection fallback reason (repair phase): \(reason)")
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
        #if DEBUG
        print("[Reflection] Reflection fallback card created (parse repair path): rule-based-engine")
        print("[Reflection] Reflection fallback title: \(fallbackDraft.title)")
        print("[Reflection] Reflection fallback summary preview: \(ReflectionPipelineDebugLogging.safePreview(fallbackDraft.summary, maxLength: 100))")
        #endif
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

    private func parse(_ raw: String, type: MemoryInsightType, theme: ReflectionTheme, evidenceThoughts: [Thought]) -> ParseAttempt {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw) else {
            #if DEBUG
            print("[Reflection] Reflection JSON extraction success: false")
            print("[Reflection] Reflection JSON parse success: false")
            print("[Reflection] Reflection validation success: false")
            print("🪞 Reflection JSON extraction success: false")
            print("🪞 Reflection JSON parse success: false")
            print("🪞 Reflection validation success: false")
            #endif
            return .failure(.extractionFailed)
        }
        #if DEBUG
        print("[Reflection] Reflection JSON extraction success: true")
        print("🪞 Reflection JSON extraction success: true")
        #endif
        guard let data = extracted.data(using: .utf8) else {
            #if DEBUG
            print("[Reflection] Reflection JSON parse success: false (utf8 data)")
            print("🪞 Reflection JSON parse success: false")
            #endif
            return .failure(.parseFailed)
        }

        let payload = decodedReflectionPayload(from: data)
            ?? decodedReflectionPayloadFromFlexibleDictionary(from: data)
        guard let payload else {
            #if DEBUG
            print("[Reflection] Reflection JSON parse success: false (decoder+fallback)")
            print("🪞 Reflection JSON parse success: false")
            #endif
            return .failure(.parseFailed)
        }

        guard !ReflectionInsightValidator.looksLikePromptEcho(payload.title),
              !ReflectionInsightValidator.looksLikePromptEcho(payload.summary) else {
            #if DEBUG
            print("[Reflection] Reflection JSON parse success: false (prompt echo rejection)")
            #endif
            return .failure(.validationFailed)
        }

        let finalTitle = ReflectionInsightValidator.cleanTitle(payload.title)
        let finalSummary = ReflectionInsightValidator.cleanSummary(payload.summary)
        #if DEBUG
        print("[Reflection] Reflection JSON parse success: true")
        print("🪞 Reflection JSON parse success: true")
        #endif
        let normalizedTypeLabelNote = normalizeTypeLabel(payload.typeLabel ?? "")
        #if DEBUG
        print("[Reflection] Reflection typeLabel decoded: \(normalizedTypeLabelNote ?? "nil")")
        #endif

        guard finalTitle.split(separator: " ").count <= 8,
              finalSummary.split(separator: " ").count <= 28 else {
            #if DEBUG
            print("[Reflection] Reflection fallback reason (parse path): length guard failed")
            #endif
            return .failure(.validationFailed)
        }

        guard ReflectionInsightValidator.isValidTitle(finalTitle, summary: finalSummary, type: type),
              ReflectionInsightValidator.isValidSummary(finalSummary, type: type) else {
            #if DEBUG
            print("[Reflection] Reflection fallback reason (parse path): validator rejection")
            #endif
            return .failure(.validationFailed)
        }
        guard ReflectionInsightValidator.isEvidenceGrounded(
            title: finalTitle,
            summary: finalSummary,
            evidenceThoughts: evidenceThoughts
        ) else {
            #if DEBUG
            print("[Reflection] Reflection fallback reason (parse path): evidence not grounded in saved memories")
            #endif
            return .failure(.validationFailed)
        }
        #if DEBUG
        print("[Reflection] Reflection validation success: true")
        #endif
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
        let primary = ReflectionTitleBuilder.evidenceAwareFallbackDraft(
            type: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            evidenceThoughts: evidenceThoughts
        )

        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeats = repeatedWords(in: evidenceThoughts)
        let theme = ReflectionThemeResolver.resolveTheme(
            evidenceThoughts: evidenceThoughts,
            tags: tags,
            repeatedWords: repeats
        )
        let themeFallback = ReflectionTitleBuilder.fallbackForTheme(theme)
        let candidates: [(String, String)] = [
            primary,
            (themeFallback.title, themeFallback.summary)
        ]

        for (titleCandidate, summaryCandidate) in candidates {
            guard ReflectionInsightValidator.isValidTitle(titleCandidate, summary: summaryCandidate, type: type),
                  ReflectionInsightValidator.isValidSummary(summaryCandidate, type: type) else {
                continue
            }
            #if DEBUG
            print("🪞 Reflection detected theme fallback: \(theme.rawValue)")
            print("🪞 Reflection fallback title adopted: \(titleCandidate)")
            #endif
            return MemoryInsightDraft(title: titleCandidate, summary: summaryCandidate, engine: .ruleBased)
        }

        let snippets = evidenceThoughts.map { thought in
            thought.content
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .split(separator: ".")
                .first
                .map(String.init) ?? ""
        }
        let dynamicTitle = ReflectionTitleBuilder.dynamicTitleFromSignals(
            tags: tags,
            repeatedWords: repeats,
            evidenceCount: evidenceThoughts.count
        )
        let dynamicSummary = ReflectionTitleBuilder.dynamicSummaryFromSignals(
            tags: tags,
            repeatedWords: repeats,
            snippets: snippets,
            evidenceCount: evidenceThoughts.count
        )
        return MemoryInsightDraft(title: dynamicTitle, summary: dynamicSummary, engine: .ruleBased)
    }

    /// Primary decode path mirroring ReflectionSummaryResponse, then forgiving dictionary lookups.
    private func decodedReflectionPayload(from data: Data) -> (title: String, summary: String, typeLabel: String?)? {
        if let decoded = try? JSONDecoder().decode(ReflectionSummaryResponse.self, from: data) {
            return (decoded.title, decoded.summary, decoded.typeLabel)
        }
        return nil
    }

    private func decodedReflectionPayloadFromFlexibleDictionary(from data: Data) -> (title: String, summary: String, typeLabel: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let dict = flattenNestedReflectionPayload(root)

        guard let title = firstNonEmpty(dict, keys: ["title", "Title", "headline"]),
              let summary = firstNonEmpty(dict, keys: ["summary", "Summary", "body", "overview"]) else {
            return nil
        }
        let rawType = dict["typeLabel"] as? String
            ?? dict["type_label"] as? String
            ?? dict["TypeLabel"] as? String
            ?? dict["kind"] as? String
            ?? dict["theme"] as? String
        return (title.trimmingCharacters(in: .whitespacesAndNewlines),
                summary.trimmingCharacters(in: .whitespacesAndNewlines),
                rawType?.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Smaller models often wrap fields in `{ "memory": { "title": ... } }`; accept that shape if top-level lacks title/summary.
    private func flattenNestedReflectionPayload(_ dict: [String: Any]) -> [String: Any] {
        let titleKeys = ["title", "Title", "headline"]
        let summaryKeys = ["summary", "Summary", "body", "overview"]
        if firstNonEmpty(dict, keys: titleKeys) != nil, firstNonEmpty(dict, keys: summaryKeys) != nil {
            return dict
        }
        let wrappers = ["memory", "Memory", "reflection", "Reflection", "insight", "Insight", "payload", "data", "result", "output", "content"]
        for key in wrappers {
            guard let inner = dict[key] as? [String: Any] else { continue }
            let flat = flattenNestedReflectionPayload(inner)
            if firstNonEmpty(flat, keys: titleKeys) != nil, firstNonEmpty(flat, keys: summaryKeys) != nil {
                return flat
            }
        }
        return dict
    }

    private func firstNonEmpty(_ dict: [String: Any], keys: [String]) -> String? {
        for key in keys {
            guard let any = dict[key] else { continue }
            let trimmed: String
            switch any {
            case let raw as String:
                trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            case let num as NSNumber:
                trimmed = num.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            default:
                continue
            }
            if !trimmed.isEmpty { return trimmed }
        }
        return nil
    }

    private func normalizeTypeLabel(_ raw: String) -> String? {
        guard !raw.isEmpty else { return nil }
        let lowered = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch lowered {
        case "recurring pattern", "pattern":
            return "Recurring pattern"
        case "connected thread", "thread":
            return "Connected thread"
        case "unfinished loop", "loop":
            return "Unfinished loop"
        case "top theme", "theme":
            return "Top theme"
        case "gentle signal", "gentle reminder":
            return "Gentle signal"
        default:
            return raw
        }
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
