import Foundation

protocol GroundedRecallAnswerService {
    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer
}

struct GroundedRecallAnswer {
    let answer: String
    let engine: LocalIntelligenceEngine
    let usedThoughtIds: [String]
}

final class LocalGroundedRecallAnswerService: GroundedRecallAnswerService {
    private let generationService: LocalGenerationService
    private let minAnswerLength = 12

    init(generationService: LocalGenerationService) {
        self.generationService = generationService
    }

    func generateAnswer(
        query: String,
        memories: [VectorSearchResult]
    ) async throws -> GroundedRecallAnswer {
        guard !memories.isEmpty else {
            return GroundedRecallAnswer(
                answer: "I couldn’t find enough related memories yet.",
                engine: .ruleBased,
                usedThoughtIds: []
            )
        }

        let topMemories = Array(memories.prefix(5))
        let usedThoughtIds = topMemories.map { $0.thought.id }

        if generationService.modelIdentifier == "template-fallback" {
            return GroundedRecallAnswer(
                answer: templateAnswer(query: query, memories: topMemories),
                engine: .ruleBased,
                usedThoughtIds: usedThoughtIds
            )
        }

        let prompt = buildPrompt(query: query, memories: topMemories)
        #if DEBUG
        let memoryPreview = topMemories
            .prefix(2)
            .map { short($0.thought.content, max: 80) }
            .joined(separator: " | ")
        print("🧠 Recall original query: \(short(query, max: 120))")
        print("🧠 Recall generation engine: \(generationService.modelIdentifier)")
        print("🧠 Recall retrieved memory count: \(topMemories.count)")
        print("🧠 Recall generation attempted: true")
        print("🧠 Recall memory preview: \(memoryPreview)")
        print("🧠 Recall prompt characters: \(prompt.count)")
        #endif

        do {
            try await generationService.prepare()
            let generated = try await generationService.generate(
                prompt: prompt,
                maxTokens: 80,
                temperature: 0.1
            )
            let cleaned = cleanGeneratedAnswer(generated)
            #if DEBUG
            print("🧠 Recall raw generation preview: \(short(generated.trimmingCharacters(in: .whitespacesAndNewlines), max: 160))")
            print("🧠 Recall cleaned answer preview: \(short(cleaned, max: 160))")
            #endif

            if cleaned.isEmpty { throw LocalGenerationError.emptyOutput }

            let validation = validateAnswer(
                cleaned,
                query: query,
                memories: topMemories
            )
            if !validation.isValid {
                let fallback = templateAnswer(query: query, memories: topMemories)
                #if DEBUG
                print("🧠 Recall answer validation passed: false")
                print("🧠 Recall rejection reason: \(validation.rejectionReason ?? "unknown")")
                print("🧠 Recall fallback used: true")
                print("🧠 Recall final answer preview: \(short(fallback, max: 160))")
                #endif
                return GroundedRecallAnswer(answer: fallback, engine: .templateFallback, usedThoughtIds: usedThoughtIds)
            }

            let usedFallback = (generationService as? LocalGenerationRouterService)?.didUseFallbackOnLastGenerate == true
            let engine: LocalIntelligenceEngine = usedFallback ? .templateFallback : .llamaLocal
            #if DEBUG
            print("🧠 Recall answer validation passed: true")
            print("🧠 Recall generated answer length: \(cleaned.count)")
            if usedFallback {
                print("↩️ Recall answer engine: template-fallback")
            } else {
                print("✅ Recall answer engine: llama-local")
            }
            print("🧠 Recall fallback used: \(usedFallback)")
            print("🧠 Recall final answer preview: \(short(cleaned, max: 160))")
            #endif
            return GroundedRecallAnswer(answer: cleaned, engine: engine, usedThoughtIds: usedThoughtIds)
        } catch {
            let fallback = templateAnswer(query: query, memories: topMemories)
            #if DEBUG
            print("🧠 Recall generation attempted: true")
            print("🧠 Recall answer validation passed: false")
            print("🧠 Recall rejection reason: generation_error")
            print("🧠 Recall generation fallback: true error=\(error.localizedDescription)")
            print("↩️ Recall answer engine: template-fallback")
            print("🧠 Recall fallback used: true")
            print("🧠 Recall final answer preview: \(short(fallback, max: 160))")
            #endif
            return GroundedRecallAnswer(answer: fallback, engine: .templateFallback, usedThoughtIds: usedThoughtIds)
        }
    }

    private func templateAnswer(query: String, memories: [VectorSearchResult]) -> String {
        let top = Array(memories.prefix(3))
        guard !top.isEmpty else {
            return "I couldn’t find enough related memories yet."
        }

        let tags = top.flatMap { $0.thought.tags }.prefix(3).joined(separator: ", ")
        if !tags.isEmpty, tags.count > 3 {
            return "A few recent memories suggest themes around \(tags)."
        }

        let snippets = top.map { summarizeMemoryFragment($0.thought.content) }
        if snippets.isEmpty {
            return "I couldn’t find enough related memories yet."
        }

        if snippets.count == 1 {
            return "A recent memory suggests \(snippets[0])."
        }

        let lead = snippets[0]
        let tail = snippets[1]
        if snippets.count >= 3 {
            return "A few recent memories suggest \(lead), \(tail), and \(snippets[2])."
        }
        return "A few recent memories suggest \(lead) and \(tail)."
    }

    private func buildPrompt(query: String, memories: [VectorSearchResult]) -> String {
        let memoryLines = memories.enumerated().map { _, result in
            let content = short(result.thought.content, max: 220)
            return "- \(content)"
        }.joined(separator: "\n")

        return """
        Answer the question using only the memories below.

        Rules:
        - Write 1 to 3 short sentences.
        - Do not repeat yourself.
        - Do not quote the memories.
        - Do not write labels like "User:".
        - Do not write labels like "Question:".
        - Do not create a new question.
        - Do not diagnose.
        - Do not give medical advice.
        - If the memories are not enough, say: "I couldn’t find enough related memories yet."

        Question:
        \(query)

        Memories:
        \(memoryLines)

        Answer:
        """
    }

    private func validateAnswer(
        _ answer: String,
        query: String,
        memories: [VectorSearchResult]
    ) -> (isValid: Bool, rejectionReason: String?) {
        let cleaned = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return (false, "empty") }
        if cleaned.count < minAnswerLength { return (false, "too_short") }
        if cleaned.count > 450 { return (false, "too_long") }

        let lowered = cleaned.lowercased()
        if lowered.contains("neuroline:") { return (false, "contains_neuroline_label") }
        if lowered.contains("user:") { return (false, "contains_user_label") }
        if lowered.contains("answer:") { return (false, "contains_answer_label") }
        if lowered.hasPrefix("question:") { return (false, "starts_with_question_prefix") }
        if lowered.contains("user asked:") { return (false, "contains_prompt_marker_user") }
        if lowered.contains("retrieved memories:") { return (false, "contains_prompt_marker_memories") }
        if lowered.contains("answer directly:") { return (false, "contains_prompt_marker_answer_directly") }
        if lowered.contains("do not ") || lowered.contains("you are neuroline") { return (false, "contains_prompt_instructions") }
        if lowered.contains("```") || lowered.contains("{\"") || lowered.contains("}]") { return (false, "contains_code_or_json") }
        if lowered.contains("memories:") { return (false, "contains_prompt_label_memories") }

        if cleaned.hasSuffix("?") {
            return (false, "ends_with_question_mark")
        }

        let sentences = splitSentences(cleaned)
        if sentences.count > 3 { return (false, "too_many_sentences") }
        if hasRepeatedSentence(sentences) { return (false, "repeated_sentence") }
        if hasRepeatedPhrase(lowered) { return (false, "repeated_phrase") }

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
        if maxCopyOverlap > 0.85 {
            return (false, "mostly_verbatim_memory_copy")
        }

        if isRawQuoteOnly(cleaned) {
            return (false, "raw_quote_only")
        }

        return (true, nil)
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
        if phrase.isEmpty { phrase = "a recurring concern" }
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
        text = dedupedSentences.prefix(3).joined(separator: " ")
        text = short(text, max: 450).trimmingCharacters(in: .whitespacesAndNewlines)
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
