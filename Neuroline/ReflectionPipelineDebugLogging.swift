import Foundation

#if DEBUG

enum ReflectionPipelineDebugLogging {
    static func safePreview(_ text: String, maxLength: Int) -> String {
        let flattened = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard flattened.count > maxLength else { return flattened }
        return String(flattened.prefix(maxLength)) + "…"
    }

    /// Maps stored embedding identifiers to concise DEBUG-only labels (not shown in UI).
    static func embeddingEngineLabel(forStoredModel model: String?) -> String {
        guard let model, !model.isEmpty else { return "unavailable" }
        let lower = model.lowercased()
        if lower.contains("bge") {
            return "bge-local"
        }
        if lower.contains("placeholder") {
            return "skipped"
        }
        return "bge-local-compatible"
    }

    /// DEBUG-only label for the text generation backend (aligned with Llama/smollm GGUF pipeline).
    static func reflectionGenerationEngineLabel(modelIdentifier: String) -> String {
        let trimmed = modelIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "unavailable" }
        let lower = trimmed.lowercased()
        if lower.contains("smol") || lower.contains("llama.cpp") || lower.contains("generation") {
            return "llama-local"
        }
        return trimmed
    }

    static func topCosineScores(vectorsByThoughtId: [String: [Float]], limit: Int) -> [Float] {
        let ids = Array(vectorsByThoughtId.keys)
        guard ids.count >= 2 else { return [] }
        var scores: [Float] = []
        scores.reserveCapacity(min(128, ids.count * ids.count / 2))
        for i in 0..<ids.count {
            for j in (i + 1)..<ids.count {
                guard let va = vectorsByThoughtId[ids[i]],
                      let vb = vectorsByThoughtId[ids[j]],
                      va.count == vb.count
                else { continue }
                scores.append(EmbeddingMath.cosineSimilarity(va, vb))
            }
        }
        return scores.sorted(by: >).prefix(limit).map { $0 }
    }

    static func logGroundingForFinalCards(_ insights: [MemoryInsight], thoughtIndex: [String: Thought]) {
        let titlesLower = insights.map { $0.title.lowercased() }
        var duplicateTitleWarnings = 0

        for (idx, insight) in insights.enumerated() {
            let evid = insight.evidenceThoughtIds.compactMap { thoughtIndex[$0] }
            let previews = evid.map { safePreview($0.content, maxLength: 40) }

            print("[Reflection] ── Final card \(idx + 1) / \(insights.count)")
            print("[Reflection] Card title: \(insight.title)")
            print("[Reflection] Insight type: \(insight.insightType.rawValue)")
            print("[Reflection] Evidence count: \(insight.evidenceThoughtIds.count)")
            print("[Reflection] Evidence thought IDs: \(insight.evidenceThoughtIds)")
            print("[Reflection] Evidence short previews: \(previews)")

            var warnings: [String] = []

            if insight.evidenceThoughtIds.isEmpty {
                warnings.append("no evidence IDs")
            }

            let titleGeneric = ReflectionInsightValidator.isOverlyGenericTitle(insight.title)
            if titleGeneric {
                warnings.append("title flagged as overly generic")
            }

            let evidenceBlob = evid
                .map { [$0.content, $0.tags.joined(separator: " ")].joined(separator: " ") }
                .joined(separator: " ")
                .lowercased()
            let titleTokens = meaningfulTokens(from: insight.title)
            let summaryTokens = meaningfulTokens(from: insight.summary)
            let groundingTokens = titleTokens.union(summaryTokens)
            let evidenceTokenSet = Set(meaningfulTokens(from: evidenceBlob))
            let overlap = !groundingTokens.intersection(evidenceTokenSet).isEmpty
                || overlapsMeaningfulTheme(groundingTokens, evidenceThoughts: evid)
                || overlapsTags(insight.title, insight.summary, evidenceThoughts: evid)

            if !groundingTokens.isEmpty, !overlap, !evid.isEmpty {
                warnings.append("limited overlap between title/summary tokens and evidence text/tags")
            }

            let dupCount = titlesLower.filter { $0 == insight.title.lowercased() }.count
            if dupCount > 1 {
                duplicateTitleWarnings += 1
                warnings.append("duplicate title among rendered cards (\(dupCount)×)")
            }

            let passed = insight.evidenceThoughtIds.count > 0 && !titleGeneric && warnings.isEmpty
            print("[Reflection] Reflection grounding check passed: \(passed)")
            if let first = warnings.first {
                print("[Reflection] Reflection grounding warning: \(first)")
            }
            if warnings.count > 1 {
                print("[Reflection] Reflection grounding warnings (additional): \(warnings.dropFirst())")
            }
        }

        if duplicateTitleWarnings > 0 {
            print("[Reflection] Reflection grounding duplicate-title notes: \(duplicateTitleWarnings)")
        }
    }

    private static func meaningfulTokens(from text: String) -> Set<String> {
        let stop: Set<String> = [
            "the", "and", "that", "this", "with", "have", "from", "your", "you", "are", "was", "were",
            "has", "had", "for", "not", "but", "been", "into", "over", "more", "some", "any", "all"
        ]
        let tokens = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return Set(tokens.filter { $0.count >= 4 && !stop.contains($0) })
    }

    private static func overlapsMeaningfulTheme(_ grounding: Set<String>, evidenceThoughts: [Thought]) -> Bool {
        let themeHits = grounding.intersection(ReflectionInsightValidator.meaningfulThemeWords)
        guard !themeHits.isEmpty else { return false }
        let evidText = evidenceThoughts
            .map { "\($0.content) \($0.tags.joined(separator: " "))" }
            .joined(separator: " ")
            .lowercased()
        return themeHits.contains { evidText.contains($0) }
    }

    private static func overlapsTags(_ title: String, _ summary: String, evidenceThoughts: [Thought]) -> Bool {
        let blob = "\(title) \(summary)".lowercased()
        for tag in evidenceThoughts.flatMap(\.tags).map({ $0.lowercased() }) where tag.count >= 3 {
            if blob.contains(tag) { return true }
        }
        return false
    }
}

#else

enum ReflectionPipelineDebugLogging {
    @inline(__always)
    static func safePreview(_ text: String, maxLength: Int) -> String { "" }

    @inline(__always)
    static func embeddingEngineLabel(forStoredModel model: String?) -> String { "" }

    @inline(__always)
    static func reflectionGenerationEngineLabel(modelIdentifier: String) -> String { "" }

    @inline(__always)
    static func topCosineScores(vectorsByThoughtId: [String: [Float]], limit: Int) -> [Float] { [] }

    @inline(__always)
    static func logGroundingForFinalCards(_ insights: [MemoryInsight], thoughtIndex: [String: Thought]) {}
}

#endif
