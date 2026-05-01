import Foundation

/// Dedupes and ranks vector hits before Recall generation so the model sees diverse evidence, not repeated identical notes.
enum RecallEvidenceProcessor {
    enum QueryFlavor {
        case planToday
        case broadThinking
        case other
    }

    /// Normalizes body text so near-identical saves collapse together.
    static func normalizedContentKey(_ content: String) -> String {
        content.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    static func queryFlavor(for query: String) -> QueryFlavor {
        let l = query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if l.contains("plan") || l.contains("today") || l.contains("tomorrow")
            || l.contains("schedule") || l.contains("remind") || l.contains("reminder")
            || l.contains("todo") || l.contains("tasks") || l.contains("deadline") {
            return .planToday
        }
        if l.contains("lately") || l.contains("been thinking") || l.contains("have i been thinking")
            || l.contains("what've i been") || l.contains("what have i been")
            || l.contains("thinking about recently") || l.contains("thinking recently")
            || l.contains("been on my mind") {
            return .broadThinking
        }
        return .other
    }

    /// Merges exact and near-identical memories; preserves best score representative; stamps `mergedDuplicateCount`.
    static func dedupeVectorResults(_ results: [VectorSearchResult]) -> (deduped: [VectorSearchResult], duplicatesRemoved: Int) {
        let sorted = results.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.thought.createdAt > $1.thought.createdAt
        }
        var stacks: [(VectorSearchResult, Int)] = []
        var removed = 0

        for r in sorted {
            if let idx = stacks.firstIndex(where: { isDuplicateContent($0.0.thought.content, r.thought.content) }) {
                removed += 1
                let (existing, cnt) = stacks[idx]
                let keeper = r.score >= existing.score ? r : existing
                stacks[idx] = (keeper, cnt + 1)
            } else {
                stacks.append((r, 1))
            }
        }

        let deduped = stacks.map { pair in
            VectorSearchResult(thought: pair.0.thought, score: pair.0.score, mergedDuplicateCount: pair.1)
        }
        return (deduped, removed)
    }

    static func prioritizeForRecall(query: String, results: [VectorSearchResult]) -> [VectorSearchResult] {
        let flavor = queryFlavor(for: query)
        return results.sorted {
            boostedScore(for: $0, queryFlavor: flavor) > boostedScore(for: $1, queryFlavor: flavor)
        }
    }

    static func boostedScore(for result: VectorSearchResult, queryFlavor: QueryFlavor) -> Float {
        var s = result.score
        let tags = result.thought.tags.map { $0.lowercased() }
        switch queryFlavor {
        case .planToday:
            if tags.contains(where: { ["reminder", "decision", "intention", "todo", "work"].contains($0) }) {
                s += 0.04
            }
        case .broadThinking, .other:
            break
        }
        return s
    }

    static func wordSet(for text: String) -> Set<String> {
        let key = normalizedContentKey(text)
        let parts = key.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return Set(parts.filter { $0.count >= 3 })
    }

    /// True when two saves are duplicates or overwhelmingly the same wording.
    static func isDuplicateContent(_ a: String, _ b: String) -> Bool {
        let ka = normalizedContentKey(a)
        let kb = normalizedContentKey(b)
        if ka == kb { return true }
        if ka.isEmpty || kb.isEmpty { return false }
        let sa = wordSet(for: ka)
        let sb = wordSet(for: kb)
        if sa.isEmpty, sb.isEmpty {
            let diff = Double(abs(ka.count - kb.count)) / Double(max(ka.count, kb.count))
            return diff < 0.08
        }
        let intersection = sa.intersection(sb).count
        let union = sa.union(sb).count
        guard union > 0 else { return false }
        let jaccard = Double(intersection) / Double(union)
        if jaccard >= 0.88 { return true }
        /// Short notes: substring containment catches tiny edits.
        if ka.count <= 160, kb.count <= 160 {
            if ka.contains(kb) || kb.contains(ka) { return true }
        }
        return false
    }
}
