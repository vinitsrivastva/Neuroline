import Foundation

final class ReflectionInsightEngine {
    private let thoughtRepository: ThoughtRepository
    private let thoughtEmbeddingRepository: ThoughtEmbeddingRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let memoryInsightRepository: MemoryInsightRepository
    private let summaryService: ReflectionSummaryService
    private let pipeline = LocalAIPipeline.shared
    private var requireModelGeneratedInsights: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    init(
        thoughtRepository: ThoughtRepository,
        thoughtEmbeddingRepository: ThoughtEmbeddingRepository,
        memoryLinkRepository: MemoryLinkRepository,
        memoryInsightRepository: MemoryInsightRepository,
        summaryService: ReflectionSummaryService
    ) {
        self.thoughtRepository = thoughtRepository
        self.thoughtEmbeddingRepository = thoughtEmbeddingRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.memoryInsightRepository = memoryInsightRepository
        self.summaryService = summaryService
    }

    func generateInsights(timeframeDays: Int = 30) async throws -> [MemoryInsight] {
        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -timeframeDays, to: end) ?? end.addingTimeInterval(-30 * 24 * 3600)
        let thoughts = try await thoughtRepository.fetchThoughts(from: start, to: end)

        #if DEBUG
        print("🪞 Reflection thoughts analyzed: \(thoughts.count)")
        #endif

        guard thoughts.count >= 3 else {
            try await memoryInsightRepository.replaceRecentInsights([])
            return []
        }

        var insights: [MemoryInsight] = []
        let thoughtIndex = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0) })
        var seenInsightKeys = Set<String>()

        let ignoredTags: Set<String> = [
            "thought", "reflection", "reminder", "idea", "decision", "intention",
            "note", "misc", "random"
        ]
        let preferredTags: Set<String> = [
            "family", "rest", "energy", "clarity", "walking", "work", "career",
            "startup", "creativity", "health", "money", "focus", "routine", "sleep"
        ]
        let allTags = thoughts.flatMap(\.tags).map { $0.lowercased() }.filter { !ignoredTags.contains($0) }
        let tagCounts = Dictionary(allTags.map { ($0, 1) }, uniquingKeysWith: +)
        #if DEBUG
        print("🪞 Reflection top tags: \(tagCounts.sorted { $0.value > $1.value }.prefix(5))")
        #endif

        if let topTag = tagCounts
            .filter({ preferredTags.contains($0.key) })
            .max(by: { $0.value < $1.value }),
           topTag.value >= 2 {
            let topTags = tagCounts
                .filter { preferredTags.contains($0.key) }
                .sorted { $0.value > $1.value }
                .prefix(3)
                .map(\.key)
            let evidence = thoughts
                .filter { thought in thought.tags.contains { topTags.contains($0.lowercased()) } }
                .prefix(5)
                .map(\.id)
            let themeConfidence: Double = topTag.value >= 3 ? 0.75 : (topTag.value == 2 ? 0.65 : 0.50)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .topTheme,
                draftTitle: ReflectionTitleBuilder.titleForTopTags(topTags),
                draftSummary: ReflectionTitleBuilder.summaryForTopTags(topTags),
                evidenceThoughtIds: evidence,
                confidence: themeConfidence,
                thoughtIndex: thoughtIndex
            )
        } else if !tagCounts.isEmpty {
            let evidence = thoughts.prefix(3).map(\.id)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .topTheme,
                draftTitle: "A few early signals",
                draftSummary: "Your recent thoughts are starting to form a private memory trail.",
                evidenceThoughtIds: evidence,
                confidence: 0.45,
                thoughtIndex: thoughtIndex
            )
        }

        let allEmbeddings = try await thoughtEmbeddingRepository.fetchAllEmbeddings(model: nil)
        var vectorsByThoughtId: [String: [Float]] = [:]
        for embedding in allEmbeddings where thoughtIndex[embedding.thoughtId] != nil {
            vectorsByThoughtId[embedding.thoughtId] = embedding.vector
        }
        let clusters = try await pipeline.runReflection {
            self.buildClusters(vectorsByThoughtId: vectorsByThoughtId, minSimilarity: 0.80)
        }
        #if DEBUG
        print("🪞 Reflection clusters found: \(clusters.count)")
        #endif
        if let largestCluster = clusters.max(by: { $0.count < $1.count }), largestCluster.count >= 2 {
            let evidenceIds = Array(largestCluster.prefix(4))
            let title = clusterTitle(from: evidenceIds, thoughtIndex: thoughtIndex)
            let clusterSummary = clusterSummary(from: evidenceIds, thoughtIndex: thoughtIndex)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .embeddingCluster,
                draftTitle: title,
                draftSummary: clusterSummary,
                evidenceThoughtIds: evidenceIds,
                confidence: largestCluster.count >= 3 ? 0.72 : 0.64,
                thoughtIndex: thoughtIndex
            )
        }

        let stopWords: Set<String> = [
            "the","and","is","to","i","a","of","for","in","it","this","that","have","been","am","are","was","were","my","me","with","on","at","from","as","by","or","but","so","just","really","very","want","need"
        ]
        let meaningfulWords: Set<String> = [
            "rest","tired","break","pause","energy","walk","clarity","clear","family","work","idea","build","decision","sleep","stress","disconnect","slow","focus","mom","job"
        ]
        let wordsByThought: [(String, Set<String>)] = thoughts.map { thought in
            let tokens = thought.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            let filtered = Set(tokens.filter { token in
                if meaningfulWords.contains(token) { return true }
                return token.count >= 4 && !stopWords.contains(token)
            })
            return (thought.id, filtered)
        }
        var wordToThoughtIds: [String: Set<String>] = [:]
        for (thoughtId, words) in wordsByThought {
            for word in words {
                wordToThoughtIds[word, default: []].insert(thoughtId)
            }
        }
        let repeatedMeaningful = wordToThoughtIds
            .filter { meaningfulWords.contains($0.key) && $0.value.count >= 2 }
            .sorted { $0.value.count > $1.value.count }
        #if DEBUG
        print("🪞 Reflection repeated words: \(repeatedMeaningful.prefix(5).map { "\($0.key)=\($0.value.count)" })")
        #endif

        if let recurring = repeatedMeaningful.first {
            let word = recurring.key
            let evidence = Array(recurring.value.prefix(5))
            let title = ReflectionTitleBuilder.dynamicTitleFromSignals(
                tags: [],
                repeatedWords: [word],
                evidenceCount: evidence.count
            )
            let summary = ReflectionTitleBuilder.dynamicSummaryFromSignals(
                tags: [],
                repeatedWords: [word],
                snippets: evidence.compactMap { thoughtIndex[$0]?.content },
                evidenceCount: evidence.count
            )
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .recurringPattern,
                draftTitle: title,
                draftSummary: summary,
                evidenceThoughtIds: evidence,
                confidence: recurring.value.count >= 3 ? 0.70 : 0.60,
                thoughtIndex: thoughtIndex
            )
        }

        var loopEvidence: [String] = []
        for thought in thoughts.prefix(16) {
            guard thought.type != .decision, thought.type != .reminder, thought.type != .intention else { continue }
            let links = try await memoryLinkRepository.fetchLinks(for: thought.id)
            let similarCount = clusters.first(where: { $0.contains(thought.id) })?.count ?? 1
            if links.count >= 2 || similarCount >= 2 {
                loopEvidence.append(thought.id)
            }
            if loopEvidence.count >= 5 { break }
        }
        if loopEvidence.count >= 2 {
            let loopThoughts = loopEvidence.compactMap { thoughtIndex[$0] }
            let joinedTags = loopThoughts.flatMap(\.tags).map { $0.lowercased() }
            let topLoopTag = Dictionary(joinedTags.map { ($0, 1) }, uniquingKeysWith: +).max(by: { $0.value < $1.value })?.key
            let loopTitle = ReflectionTitleBuilder.dynamicTitleFromSignals(
                tags: topLoopTag.map { [$0] } ?? [],
                repeatedWords: [],
                evidenceCount: loopEvidence.count
            )
            let loopSummary = ReflectionTitleBuilder.dynamicSummaryFromSignals(
                tags: topLoopTag.map { [$0] } ?? [],
                repeatedWords: [],
                snippets: loopThoughts.map(\.content),
                evidenceCount: loopEvidence.count
            )
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .unfinishedLoop,
                draftTitle: loopTitle,
                draftSummary: loopSummary,
                evidenceThoughtIds: loopEvidence,
                confidence: 0.65,
                thoughtIndex: thoughtIndex
            )
        } else if let fallback = repeatedMeaningful.first, fallback.value.count >= 2 {
            let evidenceIds = Array(fallback.value.prefix(5))
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .unfinishedLoop,
                draftTitle: ReflectionTitleBuilder.dynamicTitleFromSignals(
                    tags: [],
                    repeatedWords: [fallback.key],
                    evidenceCount: evidenceIds.count
                ),
                draftSummary: ReflectionTitleBuilder.dynamicSummaryFromSignals(
                    tags: [],
                    repeatedWords: [fallback.key],
                    snippets: evidenceIds.compactMap { thoughtIndex[$0]?.content },
                    evidenceCount: evidenceIds.count
                ),
                evidenceThoughtIds: evidenceIds,
                confidence: 0.55,
                thoughtIndex: thoughtIndex
            )
        }

        let reminders = thoughts.filter { $0.type == .reminder || $0.type == .intention || $0.tags.contains(where: { $0.lowercased() == "reminder" }) }
        if let reminder = reminders.first {
            let reminderSnippet = reminder.content.split(separator: ".").first.map(String.init) ?? "a recent reminder"
            let concise = reminderSnippet.prefix(60)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .gentleReminder,
                draftTitle: "A small reminder",
                draftSummary: "You saved something that may still matter: \(concise).",
                evidenceThoughtIds: [reminder.id],
                confidence: 0.60,
                thoughtIndex: thoughtIndex
            )
        }

        if let connected = try await thoughtsWithConnectedLinks(thoughts: thoughts).first {
            let evidenceThoughtIds = Array(Set([connected.id] + (try await memoryLinkRepository.fetchLinks(for: connected.id)).prefix(3).map { $0.targetThoughtId }))
            let threadTag = connected.tags.first(where: { !$0.isEmpty }) ?? "recent memories"
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .connectedThread,
                draftTitle: ReflectionTitleBuilder.dynamicTitleFromSignals(
                    tags: connected.tags.map { $0.lowercased() },
                    repeatedWords: [],
                    evidenceCount: evidenceThoughtIds.count
                ),
                draftSummary: "Several recent entries connect around \(threadTag).",
                evidenceThoughtIds: evidenceThoughtIds,
                confidence: 0.62,
                thoughtIndex: thoughtIndex
            )
        }

        if insights.isEmpty {
            let evidence = thoughts.prefix(3).map(\.id)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .recurringPattern,
                draftTitle: "A few early signals",
                draftSummary: "Your recent thoughts are starting to form a private memory trail.",
                evidenceThoughtIds: evidence,
                confidence: 0.40,
                thoughtIndex: thoughtIndex
            )
        }

        let priority: [MemoryInsightType: Int] = [
            .recurringPattern: 0,
            .topTheme: 1,
            .embeddingCluster: 2,
            .connectedThread: 3,
            .gentleReminder: 4,
            .unfinishedLoop: 5
        ]
        insights = dedupeInsights(insights)
        insights = insights
            .sorted {
                let p0 = priority[$0.insightType] ?? Int.max
                let p1 = priority[$1.insightType] ?? Int.max
                if p0 == p1 { return $0.confidence > $1.confidence }
                return p0 < p1
            }
        insights = Array(insights.prefix(3))
        try await memoryInsightRepository.replaceRecentInsights(insights)
        try await memoryInsightRepository.deleteOldInsights(before: Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date.distantPast)

        #if DEBUG
        print("🪞 Reflection insights generated: \(insights.count)")
        print("🪞 Reflection insight types: \(insights.map(\.insightType.rawValue))")
        #endif

        return insights
    }

    private func buildClusters(vectorsByThoughtId: [String: [Float]], minSimilarity: Float) -> [[String]] {
        let ids = Array(vectorsByThoughtId.keys)
        guard ids.count >= 2 else { return [] }
        var parent = Dictionary(uniqueKeysWithValues: ids.map { ($0, $0) })

        func find(_ x: String) -> String {
            var node = x
            while parent[node] != node { node = parent[node] ?? node }
            return node
        }

        func union(_ a: String, _ b: String) {
            let rootA = find(a)
            let rootB = find(b)
            guard rootA != rootB else { return }
            parent[rootB] = rootA
        }

        for i in 0..<ids.count {
            for j in (i + 1)..<ids.count {
                guard let va = vectorsByThoughtId[ids[i]], let vb = vectorsByThoughtId[ids[j]] else { continue }
                if EmbeddingMath.cosineSimilarity(va, vb) >= minSimilarity {
                    union(ids[i], ids[j])
                }
            }
        }

        var groups: [String: [String]] = [:]
        for id in ids {
            groups[find(id), default: []].append(id)
        }
        return groups.values.filter { $0.count >= 2 }.sorted { $0.count > $1.count }
    }

    private func clusterTitle(from evidenceIds: [String], thoughtIndex: [String: Thought]) -> String {
        let evidenceThoughts = evidenceIds.compactMap { thoughtIndex[$0] }
        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeated = evidenceThoughts
            .flatMap { $0.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
            .filter { $0.count >= 4 }
        return ReflectionTitleBuilder.dynamicTitleFromSignals(
            tags: tags,
            repeatedWords: repeated,
            evidenceCount: evidenceThoughts.count
        )
    }

    private func clusterSummary(from evidenceIds: [String], thoughtIndex: [String: Thought]) -> String {
        let evidenceThoughts = evidenceIds.compactMap { thoughtIndex[$0] }
        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeated = evidenceThoughts
            .flatMap { $0.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
            .filter { $0.count >= 4 }
        return ReflectionTitleBuilder.dynamicSummaryFromSignals(
            tags: tags,
            repeatedWords: repeated,
            snippets: evidenceThoughts.map(\.content),
            evidenceCount: evidenceThoughts.count
        )
    }

    private func isStrongEnoughForInsight(type: MemoryInsightType, evidenceCount: Int) -> Bool {
        if type == .gentleReminder { return evidenceCount >= 1 }
        return evidenceCount >= 2
    }

    private func hasInvalidText(_ insight: MemoryInsight) -> Bool {
        !ReflectionInsightValidator.isValidTitle(insight.title, summary: insight.summary, type: insight.insightType)
        || !ReflectionInsightValidator.isValidSummary(insight.summary, type: insight.insightType)
    }

    private func sanitizedInsightIfNeeded(
        type: MemoryInsightType,
        title: String,
        summary: String,
        evidenceThoughts: [Thought]
    ) -> (String, String) {
        let cleanTitle = ReflectionInsightValidator.cleanTitle(title)
        let cleanSummary = ReflectionInsightValidator.cleanSummary(summary)
        let valid = ReflectionInsightValidator.isValidTitle(cleanTitle, summary: cleanSummary, type: type)
            && ReflectionInsightValidator.isValidSummary(cleanSummary, type: type)
        if valid && !ReflectionTitleBuilder.isMechanicalTagTitle(cleanTitle) {
            return (cleanTitle, cleanSummary)
        }
        let evidenceTags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        if !evidenceTags.isEmpty {
            let fallbackTitle = ReflectionTitleBuilder.titleForTopTags(evidenceTags)
            let fallbackSummary = ReflectionTitleBuilder.summaryForTopTags(evidenceTags)
            if ReflectionInsightValidator.isValidTitle(fallbackTitle, summary: fallbackSummary, type: type)
                && ReflectionInsightValidator.isValidSummary(fallbackSummary, type: type) {
                return (fallbackTitle, fallbackSummary)
            }
        }
        if valid {
            return (cleanTitle, cleanSummary)
        }
        let dynamicEvidenceTags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
        let repeatedWords = evidenceThoughts
            .flatMap { $0.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
            .filter { $0.count >= 4 }
        let titleFallback = ReflectionTitleBuilder.dynamicTitleFromSignals(
            tags: dynamicEvidenceTags,
            repeatedWords: repeatedWords,
            evidenceCount: evidenceThoughts.count
        )
        let summaryFallback = ReflectionTitleBuilder.dynamicSummaryFromSignals(
            tags: dynamicEvidenceTags,
            repeatedWords: repeatedWords,
            snippets: evidenceThoughts.map(\.content),
            evidenceCount: evidenceThoughts.count
        )
        return (titleFallback, summaryFallback)
    }

    private func thoughtsWithConnectedLinks(thoughts: [Thought]) async throws -> [Thought] {
        var linked: [(Thought, Int)] = []
        for thought in thoughts.prefix(20) {
            let count = try await memoryLinkRepository.countLinks(for: thought.id)
            if count >= 2 {
                linked.append((thought, count))
            }
        }
        return linked.sorted { $0.1 > $1.1 }.map(\.0)
    }

    private func appendInsight(
        to insights: inout [MemoryInsight],
        seenKeys: inout Set<String>,
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughtIds: [String],
        confidence: Double,
        thoughtIndex: [String: Thought]
    ) async throws {
        guard !evidenceThoughtIds.isEmpty else { return }
        guard isStrongEnoughForInsight(type: type, evidenceCount: evidenceThoughtIds.count) else { return }
        let insight = try await makeRefinedInsight(
            type: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            evidenceThoughtIds: evidenceThoughtIds,
            confidence: confidence,
            thoughtIndex: thoughtIndex
        )
        if hasInvalidText(insight) {
            return
        }
        let dedupeKey = "\(type.rawValue)|\(insight.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))"
        guard !seenKeys.contains(dedupeKey) else { return }
        seenKeys.insert(dedupeKey)
        insights.append(insight)
    }

    private func dedupeInsights(_ insights: [MemoryInsight]) -> [MemoryInsight] {
        var output: [MemoryInsight] = []
        var removedCount = 0
        for candidate in insights {
            if let index = output.firstIndex(where: { existing in
                let titlesSimilar = normalizedTitle(existing.title) == normalizedTitle(candidate.title)
                    || titleEditDistance(existing.title.lowercased(), candidate.title.lowercased()) <= 4
                let sameTheme = inferredTheme(existing) == inferredTheme(candidate)
                let evidenceOverlap = evidenceOverlapRatio(existing.evidenceThoughtIds, candidate.evidenceThoughtIds) >= 0.6
                return (titlesSimilar && sameTheme) || evidenceOverlap
            }) {
                let current = output[index]
                let currentScore = specificityScore(current)
                let candidateScore = specificityScore(candidate)
                if candidateScore > currentScore {
                    output[index] = candidate
                }
                removedCount += 1
            } else {
                output.append(candidate)
            }
        }
        #if DEBUG
        print("🪞 Reflection dedupe removed count: \(removedCount)")
        #endif
        return output
    }

    private func specificityScore(_ insight: MemoryInsight) -> Double {
        let titleWordCount = Double(insight.title.split(separator: " ").count)
        return insight.confidence * 2.0 + Double(insight.evidenceThoughtIds.count) + min(2.0, titleWordCount / 4.0)
    }

    private func evidenceOverlapRatio(_ lhs: [String], _ rhs: [String]) -> Double {
        let a = Set(lhs)
        let b = Set(rhs)
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        let intersection = a.intersection(b).count
        let union = a.union(b).count
        return Double(intersection) / Double(max(1, union))
    }

    private func inferredTheme(_ insight: MemoryInsight) -> ReflectionTheme {
        let tags = insight.summary.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return ReflectionThemeResolver.resolveTheme(evidenceThoughts: [], tags: tags, repeatedWords: tags)
    }

    private func normalizedTitle(_ title: String) -> String {
        title.lowercased()
            .replacingOccurrences(of: "is on your mind", with: "")
            .replacingOccurrences(of: "has been on your mind", with: "")
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func titleEditDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        var dp = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { dp[i][0] = i }
        for j in 0...b.count { dp[0][j] = j }
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        for i in 1...a.count {
            for j in 1...b.count {
                if a[i - 1] == b[j - 1] {
                    dp[i][j] = dp[i - 1][j - 1]
                } else {
                    dp[i][j] = min(dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1]) + 1
                }
            }
        }
        return dp[a.count][b.count]
    }

    private func makeRefinedInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughtIds: [String],
        confidence: Double,
        thoughtIndex: [String: Thought]
    ) async throws -> MemoryInsight {
        let evidenceThoughts = evidenceThoughtIds.compactMap { thoughtIndex[$0] }
        let normalizedDraftTitle = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let shouldRetheme = (type == .connectedThread || type == .embeddingCluster) && normalizedDraftTitle == "a connected thread"
        let rethemed: (String, String)
        if shouldRetheme {
            let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased() }
            let repeatedWords = evidenceThoughts
                .flatMap { $0.content.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
                .filter { $0.count >= 3 }
            let theme = ReflectionThemeResolver.resolveTheme(
                evidenceThoughts: evidenceThoughts,
                tags: tags,
                repeatedWords: repeatedWords
            )
            let fallback = ReflectionTitleBuilder.fallbackForTheme(theme)
            rethemed = (fallback.title, fallback.summary)
        } else {
            rethemed = (draftTitle, draftSummary)
        }
        let refined = try await summaryService.refineInsight(
            type: type,
            draftTitle: rethemed.0,
            draftSummary: rethemed.1,
            evidenceThoughts: evidenceThoughts
        )

        #if DEBUG
        print("🪞 Reflection summary engine: \(refined.engine.rawValue)")
        print("🪞 Reflection SmolLM2 used: \(refined.engine == .llamaLocal)")
        print("🪞 Reflection fallback used: \(refined.engine != .llamaLocal)")
        #endif

        if requireModelGeneratedInsights && refined.engine != .llamaLocal {
            #if DEBUG
            print("🪞 Reflection strict testing mode: skipping non-model draft for type=\(type.rawValue)")
            #endif
            return MemoryInsight(
                id: UUID().uuidString,
                insightType: type,
                title: "",
                summary: "",
                evidenceThoughtIds: evidenceThoughtIds,
                confidence: confidence,
                createdAt: Date()
            )
        }

        let sanitized = sanitizedInsightIfNeeded(
            type: type,
            title: refined.title,
            summary: refined.summary,
            evidenceThoughts: evidenceThoughts
        )
        #if DEBUG
        print("🪞 Reflection final title: \(sanitized.0)")
        print("🪞 Reflection final insight type: \(type.rawValue)")
        #endif

        return MemoryInsight(
            id: UUID().uuidString,
            insightType: type,
            title: sanitized.0,
            summary: sanitized.1,
            evidenceThoughtIds: evidenceThoughtIds,
            confidence: confidence,
            createdAt: Date()
        )
    }
}
