import Foundation

protocol GroundedRecallAnswerService {
    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer

    /// Synchronous, purely evidence-derived answer when generation or validation fails. Never a vague generic template.
    func evidenceBackedAnswer(query: String, memories: [VectorSearchResult], fallbackReason: String) -> GroundedRecallAnswer
}

struct GroundedRecallAnswer {
    let answer: String
    let engine: LocalIntelligenceEngine
    let usedThoughtIds: [String]
}

final class LocalGroundedRecallAnswerService: GroundedRecallAnswerService {
    private let generationService: LocalGenerationService
    private let minAnswerLength = 12

    private static let evidenceTagIgnore: Set<String> = [
        "thought", "reflection", "reminder", "idea", "decision", "intention",
        "note", "misc", "random"
    ]

    private static let bannedGenericAnswerSubstrings: [String] = [
        "a few recent memories point toward",
        "from your saved memories",
        "a few related memories seem connected",
        "you have been thinking about thought",
        "this is connected to your memories",
        "a connected thread",
        "family is on your mind",
        "rest keeps returning",
        "several linked memories circle",
        "your recent memories connect around reflection",
        "you seem to be thinking about things",
        "this may be important",
        "linked memories circle around thought",
        "memories circle around thought",
        "this insight",
        "based on the evidence",
    ]

    private static let bannedTechnicalSubstrings: [String] = [
        "embedding", "vector", "llama", "smollm", "bge", "gguf", "cosine", "tokenizer"
    ]

    init(generationService: LocalGenerationService) {
        self.generationService = generationService
    }

    func evidenceBackedAnswer(query: String, memories: [VectorSearchResult], fallbackReason: String) -> GroundedRecallAnswer {
        let top = Array(memories.prefix(3))
        guard !top.isEmpty else {
            #if DEBUG
            print("[Recall] Recall fallback used: true")
            print("[Recall] Recall fallback reason: \(fallbackReason)_no_memories")
            print("[Recall] Recall final answer preview: I couldn’t find enough related memories yet.")
            #endif
            return GroundedRecallAnswer(
                answer: "I couldn’t find enough related memories yet.",
                engine: .ruleBased,
                usedThoughtIds: []
            )
        }
        let text = composeQueryAwareEvidenceFallback(query: query, memories: top)
        let usedIds = top.map(\.thought.id)
        #if DEBUG
        print("[Recall] Recall generation accepted: false")
        print("[Recall] Recall fallback used: true")
        print("[Recall] Recall fallback reason: \(fallbackReason)")
        print("[Recall] Recall final answer preview: \(ReflectionPipelineDebugLogging.safePreview(text, maxLength: 160))")
        logRecallGrounding(answer: text, query: query, memories: top, phase: "evidence_fallback")
        #endif
        return GroundedRecallAnswer(answer: text, engine: .ruleBased, usedThoughtIds: usedIds)
    }

    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer {
        guard !memories.isEmpty else {
            #if DEBUG
            print("[Recall] Recall generation attempted: false")
            print("[Recall] Recall generation accepted: false")
            print("[Recall] Recall validation passed: false")
            print("[Recall] Recall rejection reason: no_memories")
            print("[Recall] Recall fallback used: false")
            print("[Recall] Recall final answer preview: I couldn’t find enough related memories yet.")
            #endif
            return GroundedRecallAnswer(
                answer: "I couldn’t find enough related memories yet.",
                engine: .ruleBased,
                usedThoughtIds: []
            )
        }

        let topMemories = Array(memories.prefix(5))
        let usedThoughtIds = topMemories.map { $0.thought.id }

        if await MainActor.run(body: { RemoteConfigService.shared.config.killRecallGeneration }) {
            CrashReportingService.shared.log("recall_generation_killed_remote")
            return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "generation_remote_disabled")
        }

        let genLabel = ReflectionPipelineDebugLogging.reflectionGenerationEngineLabel(modelIdentifier: generationService.modelIdentifier)

        if generationService.modelIdentifier == "template-fallback" {
            #if DEBUG
            print("[Recall] Recall generation attempted: false")
            print("[Recall] Recall generation accepted: false")
            print("[Recall] Recall generation engine: \(genLabel)")
            print("[Recall] Recall validation passed: false")
            print("[Recall] Recall rejection reason: template_generation_only")
            #endif
            return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "no_local_generation_model")
        }

        let prompt = buildPrompt(query: query, memories: topMemories)
        #if DEBUG
        print("[Recall] Recall generation attempted: true")
        print("[Recall] Recall generation engine: \(genLabel)")
        print("[Recall] Recall prompt character count: \(prompt.count)")
        #endif

        do {
            try await generationService.prepare()
            let generated = try await generationService.generate(
                prompt: prompt,
                maxTokens: 112,
                temperature: 0.12
            )
            let cleaned = cleanGeneratedAnswer(generated)
            #if DEBUG
            print("[Recall] Recall raw output preview: \(ReflectionPipelineDebugLogging.safePreview(generated.trimmingCharacters(in: .whitespacesAndNewlines), maxLength: 160))")
            #endif

            if cleaned.isEmpty {
                #if DEBUG
                print("[Recall] Recall validation passed: false")
                print("[Recall] Recall generation accepted: false")
                print("[Recall] Recall rejection reason: empty_output")
                #endif
                return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "empty_model_output")
            }

            let validation = validateAnswer(
                cleaned,
                query: query,
                memories: topMemories
            )
            if !validation.isValid {
                #if DEBUG
                print("[Recall] Recall validation passed: false")
                print("[Recall] Recall generation accepted: false")
                print("[Recall] Recall rejection reason: \(validation.rejectionReason ?? "unknown")")
                #endif
                return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "validation_\(validation.rejectionReason ?? "unknown")")
            }

            let grounding = groundingCheck(cleaned, query: query, memories: topMemories)
            #if DEBUG
            print("[Recall] Recall grounding check passed: \(grounding.passed)")
            if let w = grounding.warning {
                print("[Recall] Recall grounding warning: \(w)")
            }
            #endif
            if !grounding.passed {
                #if DEBUG
                print("[Recall] Recall validation passed: false")
                print("[Recall] Recall generation accepted: false")
                print("[Recall] Recall rejection reason: grounding_\(grounding.warning ?? "failed")")
                #endif
                return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "grounding_\(grounding.warning ?? "failed")")
            }

            let usedFallback = (generationService as? LocalGenerationRouterService)?.didUseFallbackOnLastGenerate == true
            let engine: LocalIntelligenceEngine = usedFallback ? .templateFallback : .llamaLocal
            #if DEBUG
            print("[Recall] Recall validation passed: true")
            print("[Recall] Recall generation accepted: true")
            print("[Recall] Recall fallback used: \(usedFallback)")
            print("[Recall] Recall final answer preview: \(ReflectionPipelineDebugLogging.safePreview(cleaned, maxLength: 160))")
            #endif
            return GroundedRecallAnswer(answer: cleaned, engine: engine, usedThoughtIds: usedThoughtIds)
        } catch {
            #if DEBUG
            print("[Recall] Recall validation passed: false")
            print("[Recall] Recall generation accepted: false")
            print("[Recall] Recall rejection reason: generation_error")
            print("[Recall] Recall generation error: \(error.localizedDescription)")
            #endif
            return evidenceBackedAnswer(query: query, memories: topMemories, fallbackReason: "generation_error")
        }
    }

    private func composeQueryAwareEvidenceFallback(query: String, memories: [VectorSearchResult]) -> String {
        let top = Array(memories.prefix(5))
        guard !top.isEmpty else {
            return "I couldn’t find enough related memories yet."
        }

        let keys = Set(top.map { RecallEvidenceProcessor.normalizedContentKey($0.thought.content) })
        if top.count >= 2, keys.count == 1 {
            let excerpt = gentleLead(firstLine(from: top[0].thought.content))
            return "You saved the same thought more than once: \(excerpt). It may be something you wanted to remember."
        }

        let flavor = RecallEvidenceProcessor.queryFlavor(for: query)

        switch flavor {
        case .planToday:
            if top.count == 1 {
                let excerpt = gentleLead(firstLine(from: top[0].thought.content))
                return "You saved one clear follow-up: \(excerpt). It appears in your recent memories, so it may be worth keeping visible."
            }
            let pieces = top.prefix(3).map { gentleLead(firstLine(from: $0.thought.content)) }
            let body = joinClauses(pieces)
            return "Your notes point to a few follow-ups: \(body)."

        case .broadThinking:
            let themes = themeLabels(from: top, max: 3)
            if themes.isEmpty {
                let excerpt = gentleLead(firstLine(from: top[0].thought.content))
                return "Lately you keep circling back to this: \(excerpt)."
            }
            if themes.count == 1 {
                return "Your recent memories seem to circle around \(themes[0])."
            }
            if themes.count == 2 {
                return "Your recent memories seem to circle around \(themes[0]) and \(themes[1])."
            }
            return "Your recent memories seem to circle around \(themes[0]), \(themes[1]), and \(themes[2])."

        case .other:
            if top.count == 1 {
                return "Looking at what you saved, \(gentleLead(firstLine(from: top[0].thought.content))) stood out."
            }
            let themes = themeLabels(from: top, max: 4)
            if themes.count >= 2 {
                return "Across a few saves, \(themes.prefix(3).joined(separator: ", ")) kept resurfacing."
            }
            let a = gentleLead(firstLine(from: top[0].thought.content))
            let b = gentleLead(firstLine(from: top[1].thought.content))
            return "You touched on \(a), and separately \(b), in recent notes."
        }
    }

    private func themeLabels(from memories: [VectorSearchResult], max: Int) -> [String] {
        var seen = Set<String>()
        var labels: [String] = []

        outer: for m in memories {
            for raw in m.thought.tags {
                let n = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                guard n.count >= 2, !Self.evidenceTagIgnore.contains(n) else { continue }
                if seen.insert(n).inserted {
                    labels.append(n)
                    if labels.count >= max { break outer }
                }
            }
        }

        guard labels.count < max else { return labels }

        for m in memories {
            let tokens = normalizedTokens(from: m.thought.content.lowercased()).filter { $0.count >= 5 }
            for t in tokens {
                if seen.insert(t).inserted {
                    labels.append(String(t.prefix(28)))
                    if labels.count >= max { return labels }
                }
            }
        }
        return labels
    }

    private func gentleLead(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = t.first else { return t }
        return String(first).uppercased() + t.dropFirst()
    }

    private func firstLine(from content: String) -> String {
        let flat = content
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let sentence = flat.split(whereSeparator: { ".!?".contains($0) }).first {
            let s = String(sentence).trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty { return short(s, max: 140) }
        }
        return short(flat, max: 140)
    }

    private func joinClauses(_ parts: [String]) -> String {
        let trimmed = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !trimmed.isEmpty else { return "a few unfinished items from your saves" }
        if trimmed.count == 1 { return trimmed[0] }
        if trimmed.count == 2 { return "\(trimmed[0]) and \(trimmed[1])" }
        let head = trimmed.dropLast().joined(separator: "; ")
        return "\(head); and \(trimmed.last!)"
    }

    #if DEBUG
    private func logRecallGrounding(
        answer: String,
        query: String,
        memories: [VectorSearchResult],
        phase: String
    ) {
        let g = groundingCheck(answer, query: query, memories: memories)
        print("[Recall] Recall grounding check passed (\(phase)): \(g.passed)")
        if let w = g.warning {
            print("[Recall] Recall grounding warning (\(phase)): \(w)")
        }
    }
    #endif

    private func buildPrompt(query: String, memories: [VectorSearchResult]) -> String {
        let numbered = memories.enumerated().map { idx, result in
            let content = short(result.thought.content, max: 200)
            return "\(idx + 1). \(content)"
        }.joined(separator: "\n")

        return """
        You answer using only these saved memories. Write in a calm, concise, personal tone—not like search results.

        Rules:
        - Warm, conversational second person (“you”).
        - Synthesize themes; never paste the same memory line twice or stutter repeats.
        - Do not invent facts beyond what appears.
        - Do not list raw memories like bullet points or quote verbatim blocks.
        - If two memories say the same thing, summarize it once—optionally noting it echoed for you.
        - If the question asks about plans/today/tomorrow/reminders, focus on actionable lines.
        - If the question asks what you’ve been thinking lately or broadly, emphasize themes across memories.
        - Avoid stock phrases (“the memories mention” over and over, “according to”).
        - No labels such as Question, Answer, User, Neuroline, Retrieved memories.
        - No markdown, bullets, hashtags, JSON, or code fences.
        - Never mention embeddings, vectors, models, similarity, or scores.
        - Keep under about 55 words. If memories are insufficient, reply exactly:
        I couldn’t find enough related memories yet.

        User question:
        \(query)

        Relevant saved memories:
        \(numbered)

        Write only the final answer (sentences).
        """
    }

    /// Lightweight overlap check; failures route to evidence-backed fallback (not user-visible errors).
    private func groundingCheck(
        _ answer: String,
        query: String,
        memories: [VectorSearchResult]
    ) -> (passed: Bool, warning: String?) {
        let lowered = answer.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if containsBannedGenericRecall(lowered) {
            return (false, "generic_answer")
        }
        let memoryBlob = memories
            .map { "\($0.thought.content.lowercased()) \($0.thought.tags.joined(separator: " ").lowercased())" }
            .joined(separator: " ")
        let overlap = tokenOverlapScore(a: lowered, b: memoryBlob)
        let substantiveMemory = Set(normalizedTokens(from: memoryBlob)).filter { $0.count >= 4 }
        let answerToks = Set(normalizedTokens(from: lowered))
        let substantiveHit = !substantiveMemory.intersection(answerToks).isEmpty

        if overlap < 0.04 && !substantiveHit {
            return (false, "weak_evidence_overlap")
        }

        let queryOverlap = tokenOverlapScore(a: lowered, b: query.lowercased())
        if queryOverlap > 0.72 && overlap < 0.11 && !substantiveHit {
            return (false, "mostly_query_paraphrase")
        }

        return (true, nil)
    }

    private func containsBannedGenericRecall(_ lowered: String) -> Bool {
        Self.bannedGenericAnswerSubstrings.contains { lowered.contains($0) }
    }

    private func containsTechnicalJargon(_ lowered: String) -> Bool {
        if lowered.range(of: #"\bmodel\b"#, options: .regularExpression) != nil {
            return true
        }
        return Self.bannedTechnicalSubstrings.contains { lowered.contains($0) }
    }

    private func validateAnswer(
        _ answer: String,
        query: String,
        memories: [VectorSearchResult]
    ) -> (isValid: Bool, rejectionReason: String?) {
        let cleaned = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return (false, "empty") }
        if cleaned.count < minAnswerLength { return (false, "too_short") }
        let wc = wordCount(cleaned)
        if wc > 80 { return (false, "too_many_words") }
        if cleaned.count > 720 { return (false, "too_long_chars") }

        let lowered = cleaned.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let loweredNorm = lowered.trimmingCharacters(in: .whitespacesAndNewlines)

        if occurrences(of: "you mentioned", in: loweredNorm) > 2 {
            return (false, "repeated_you_mentioned")
        }

        if hasStutteringPhrase(loweredNorm) {
            return (false, "repeated_phrase_stutter")
        }

        if containsBannedGenericRecall(loweredNorm) {
            return (false, "generic_answer")
        }
        if containsTechnicalJargon(loweredNorm) {
            return (false, "technical_jargon")
        }

        if loweredNorm.contains("neuroline:") { return (false, "contains_neuroline_label") }
        if loweredNorm.contains("user:") { return (false, "contains_user_label") }
        if loweredNorm.contains("answer:") { return (false, "contains_answer_label") }
        if loweredNorm.hasPrefix("question:") || loweredNorm.hasPrefix("question ") { return (false, "starts_with_question_prefix") }
        if loweredNorm.contains("user asked:") { return (false, "contains_prompt_marker_user") }
        if loweredNorm.contains("retrieved memories:") { return (false, "contains_prompt_marker_memories") }
        if loweredNorm.contains("answer directly:") { return (false, "contains_prompt_marker_answer_directly") }
        if loweredNorm.contains("do not ") || loweredNorm.contains("you are neuroline") { return (false, "contains_prompt_instructions") }

        if loweredNorm.contains("```") || loweredNorm.contains("{\"")
            || loweredNorm.contains("**") || loweredNorm.contains("__")
            || loweredNorm.range(of: #"^\s*#\s*\w"#, options: .regularExpression) != nil {
            return (false, "contains_markdown_code_or_json")
        }
        if loweredNorm.contains("memories:") { return (false, "contains_prompt_label_memories") }

        if cleaned.hasSuffix("?") {
            return (false, "ends_with_question_mark")
        }

        let sentences = splitSentences(cleaned)
        if sentences.count > 5 { return (false, "too_many_sentences") }
        if hasRepeatedSentence(sentences) { return (false, "repeated_sentence") }
        if hasRepeatedPhrase(lowered) { return (false, "repeated_phrase") }

        if isNearlyVerbatimReuse(answerLower: loweredNorm, memories: memories) {
            return (false, "verbatim_concatenated_memories")
        }

        let quoteCount = cleaned.filter { $0 == "\"" || $0 == "“" || $0 == "”" }.count / 2
        if quoteCount > 2 { return (false, "too_many_quotes") }

        let memoryText = memories.map { $0.thought.content }.joined(separator: " ").lowercased()
        let memoryOverlap = tokenOverlapScore(a: lowered, b: memoryText)
        if memoryOverlap < 0.06 {
            return (false, "low_memory_overlap")
        }

        let queryOverlap = tokenOverlapScore(a: lowered, b: query.lowercased())
        if queryOverlap > 0.7 && memoryOverlap < 0.12 {
            return (false, "mostly_query_rewrite")
        }

        let maxCopyOverlap = maxMemoryCopyRatio(answer: lowered, memories: memories)
        if maxCopyOverlap > 0.68 {
            return (false, "mostly_verbatim_memory_copy")
        }

        if isRawQuoteOnly(cleaned) {
            return (false, "raw_quote_only")
        }

        return (true, nil)
    }

    private func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    private func occurrences(of needle: String, in haystack: String) -> Int {
        guard !needle.isEmpty else { return 0 }
        var count = 0
        var searchRange = haystack.startIndex..<haystack.endIndex
        while let range = haystack.range(of: needle, options: .caseInsensitive, range: searchRange) {
            count += 1
            searchRange = range.upperBound..<haystack.endIndex
            if count > 40 { break }
        }
        return count
    }

    /// Repeated multi-word snippets (handles “phrase, phrase, phrase” without punctuation).
    private func hasStutteringPhrase(_ lowered: String) -> Bool {
        let words = lowered.split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { !$0.isEmpty }
        guard words.count >= 10 else { return false }
        let maxSpan = min(14, words.count / 2)
        for span in stride(from: max(4, maxSpan), through: 4, by: -1) {
            guard span * 2 <= words.count else { continue }
            for start in 0...(words.count - span * 2) {
                let phrase = Array(words[start..<(start + span)]).joined(separator: " ")
                guard phrase.count >= 22 else { continue }
                let tailWords = Array(words.dropFirst(start + span))
                let tailJoined = tailWords.joined(separator: " ")
                if tailJoined.contains(phrase) {
                    return true
                }
            }
        }
        return false
    }

    private func isNearlyVerbatimReuse(answerLower: String, memories: [VectorSearchResult]) -> Bool {
        for m in memories {
            let key = RecallEvidenceProcessor.normalizedContentKey(m.thought.content)
            guard key.count >= 36 else { continue }
            if answerLower.contains(key) { return true }
        }
        return false
    }

    private func truncateToWordLimit(_ text: String, maxWords: Int) -> String {
        let pieces = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).map(String.init)
        guard pieces.count > maxWords else { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return pieces.prefix(maxWords).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func tokenOverlapScore(a: String, b: String) -> Double {
        let aSet = Set(normalizedTokens(from: a))
        let bSet = Set(normalizedTokens(from: b))
        guard !aSet.isEmpty, !bSet.isEmpty else { return 0 }
        let intersection = aSet.intersection(bSet).count
        return Double(intersection) / Double(max(1, aSet.count))
    }

    private func normalizedTokens(from text: String) -> [String] {
        let stopWords: Set<String> = [
            "the", "a", "an", "and", "or", "to", "of", "in", "on", "for", "is", "are", "was", "were", "it",
            "this", "that", "i", "me", "my", "you", "your", "with", "as", "be", "am", "do", "did", "if", "at",
            "from", "about", "what", "when", "why", "how", "lately"
        ]
        return text
            .lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count > 2 && !stopWords.contains($0) }
    }

    private func summarizeMemoryFragment(_ content: String) -> String {
        let cleaned = content
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "a recurring concern" }

        var phrase = short(cleaned.lowercased(), max: 90)
        if phrase.hasPrefix("i am ") { phrase = String(phrase.dropFirst(5)) }
        if phrase.hasPrefix("i'm ") { phrase = String(phrase.dropFirst(4)) }
        if phrase.hasPrefix("i have ") { phrase = String(phrase.dropFirst(7)) }
        if phrase.hasPrefix("i feel ") { phrase = "feeling " + String(phrase.dropFirst(7)) }
        if phrase.hasPrefix("i keep ") { phrase = "repeatedly " + String(phrase.dropFirst(7)) }
        if phrase.hasPrefix("i need ") { phrase = "needing " + String(phrase.dropFirst(7)) }
        if phrase.hasPrefix("following up") { phrase = "uncertainty around feeling unwell" }

        phrase = phrase.trimmingCharacters(in: CharacterSet(charactersIn: " .,!?:;"))
        if phrase.isEmpty {
            phrase = String(cleaned.prefix(96)).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        return phrase
    }

    private func short(_ text: String, max: Int) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > max else { return cleaned }
        let idx = cleaned.index(cleaned.startIndex, offsetBy: max)
        return String(cleaned[..<idx]) + "..."
    }

    private func cleanGeneratedAnswer(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "" }

        let stopMarkers = [
            "\nNeuroline:",
            "\nUser:",
            "\nQuestion:",
            "\nMemories:",
            "\nAnswer:",
            "\n\n\n"
        ]
        for marker in stopMarkers {
            if let range = text.range(of: marker, options: .caseInsensitive) {
                text = String(text[..<range.lowerBound])
            }
        }

        text = text
            .replacingOccurrences(of: "Neuroline:", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "User:", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "Answer:", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Trim wrapping quotes
        if (text.hasPrefix("\"") && text.hasSuffix("\"")) || (text.hasPrefix("“") && text.hasSuffix("”")) {
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let dedupedSentences = dedupeSentences(splitSentences(text))
        text = dedupedSentences.prefix(5).joined(separator: " ")
        text = truncateToWordLimit(text, maxWords: 62)
        text = short(text, max: 640).trimmingCharacters(in: .whitespacesAndNewlines)
        return text
    }

    private func splitSentences(_ text: String) -> [String] {
        text
            .split(whereSeparator: { ".!?".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func dedupeSentences(_ sentences: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for sentence in sentences {
            let key = sentence.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            result.append(sentence + ".")
        }
        return result
    }

    private func hasRepeatedSentence(_ sentences: [String]) -> Bool {
        var counts: [String: Int] = [:]
        for sentence in sentences {
            let key = sentence.lowercased()
            counts[key, default: 0] += 1
            if counts[key, default: 0] > 1 {
                return true
            }
        }
        return false
    }

    private func hasRepeatedPhrase(_ text: String) -> Bool {
        let tokens = normalizedTokens(from: text)
        guard tokens.count >= 9 else { return false }
        var phraseCounts: [String: Int] = [:]
        for i in 0..<(tokens.count - 2) {
            let phrase = "\(tokens[i]) \(tokens[i + 1]) \(tokens[i + 2])"
            phraseCounts[phrase, default: 0] += 1
            if phraseCounts[phrase, default: 0] >= 3 {
                return true
            }
        }
        return false
    }

    private func maxMemoryCopyRatio(answer: String, memories: [VectorSearchResult]) -> Double {
        let answerTokens = Set(normalizedTokens(from: answer))
        guard !answerTokens.isEmpty else { return 0 }
        var maxRatio: Double = 0
        for memory in memories {
            let memoryTokens = Set(normalizedTokens(from: memory.thought.content))
            guard !memoryTokens.isEmpty else { continue }
            let overlap = answerTokens.intersection(memoryTokens).count
            let ratio = Double(overlap) / Double(max(1, answerTokens.count))
            maxRatio = max(maxRatio, ratio)
        }
        return maxRatio
    }

    private func isRawQuoteOnly(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return false }
        let quoted = (trimmed.hasPrefix("\"") && trimmed.hasSuffix("\""))
            || (trimmed.hasPrefix("“") && trimmed.hasSuffix("”"))
        return quoted && splitSentences(trimmed).count <= 1
    }
}
