import Foundation

final class ReflectionInsightEngine {
    private struct CandidateThemeSelection {
        let theme: String
        let evidenceThoughtIds: [String]
        let score: Double
        let insightType: MemoryInsightType
    }

    private struct RenderabilityResult {
        let isRenderable: Bool
        let reason: String?
    }

    private let thoughtRepository: ThoughtRepository
    private let thoughtEmbeddingRepository: ThoughtEmbeddingRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let memoryInsightRepository: MemoryInsightRepository
    private let summaryService: ReflectionSummaryService
    private let pipeline = LocalAIPipeline.shared

    /// Per `generateInsights` pass: tracks whether any on-device model card was accepted and optional evidence for a pending UI card.
    private var generationAddedModelInsight = false
    private var generationPendingEvidence: [String]?
    private var generationRefreshMode: ReflectionRefreshMode = .normal
    private var previousThoughtsRevision: String?
    private var previousOutcome: ReflectionInsightsGenerationOutcome?
    private var generationThemeSelections: [String: CandidateThemeSelection] = [:]
    private var generationCandidateInputCount = 0
    private var generationCandidateDroppedBeforeModelCount = 0
    private var generationGroupedThemes = Set<String>()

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

    func generateInsights(
        timeframeDays: Int = 30,
        refreshMode: ReflectionRefreshMode = .normal
    ) async throws -> ReflectionInsightsGenerationOutcome {
        generationAddedModelInsight = false
        generationPendingEvidence = nil
        generationRefreshMode = refreshMode
        generationThemeSelections = [:]
        generationCandidateInputCount = 0
        generationCandidateDroppedBeforeModelCount = 0
        generationGroupedThemes = []
        #if DEBUG
        print("[ReflectionRefresh] mode=\(refreshMode.rawValue)")
        #endif

        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -timeframeDays, to: end) ?? end.addingTimeInterval(-30 * 24 * 3600)
        let thoughts = try await thoughtRepository.fetchThoughts(from: start, to: end)
        let thoughtsRevision = ReflectionCacheKeyFactory.thoughtsRevision(thoughts)
        let thoughtsChanged = thoughtsRevision != previousThoughtsRevision
        #if DEBUG
        print("[ReflectionGate] thoughtsRevision=\(thoughtsRevision)")
        print("[ReflectionGate] previousThoughtsRevision=\(previousThoughtsRevision ?? "none")")
        print("[ReflectionGate] thoughtsChanged=\(thoughtsChanged)")
        #endif
        if refreshMode != .forceRegenerate && !thoughtsChanged {
            #if DEBUG
            print("[ReflectionModel] skipped=true reason=thoughts_unchanged")
            #endif
            if let previousOutcome {
                return previousOutcome
            }
            let existing = try await memoryInsightRepository.fetchRecentInsights(limit: 4)
            let reused = ReflectionInsightsGenerationOutcome(insights: existing, pendingMemoryBuild: nil)
            previousOutcome = reused
            return reused
        }

        #if DEBUG
        let tzRangeFormatter = ISO8601DateFormatter()
        tzRangeFormatter.formatOptions = [.withInternetDateTime]
        print("[Reflection] Reflection thoughts analyzed: \(thoughts.count)")
        print("[Reflection] Reflection date range: \(tzRangeFormatter.string(from: start)) … \(tzRangeFormatter.string(from: end)) (\(timeframeDays)d)")
        print("[Reflection] Reflection summary service: \(Swift.type(of: summaryService))")
        print("[Reflection] Reflection local generative Reflection flag (useLocalGenerativeModel): \(LocalGenerationRuntimeConfig.useLocalGenerativeModel)")
        #endif

        guard thoughts.count >= 3 else {
            try await memoryInsightRepository.replaceRecentInsights([])
            return ReflectionInsightsGenerationOutcome(insights: [], pendingMemoryBuild: nil)
        }

        if !ReflectionGenerationPolicy.enableReflectionFallbackCards {
            #if DEBUG
            print("[ReflectionFallback] disabled=true")
            print("[ReflectionFallback] fallbackCardCreated=false")
            #endif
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
        print("[Reflection] Reflection tag histogram (top): \(tagCounts.sorted { $0.value > $1.value }.prefix(8).map { "\($0.key):\($0.value)" }.joined(separator: ", "))")
        print("[Reflection] Reflection clustering source (initial): tags / rule-based grouping before embeddings")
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
                .sorted(by: Self.stableThoughtOrdering)
                .prefix(5)
                .map(\.id)
            let purifiedEvidence = purifyTopThemeEvidence(
                candidateEvidence: evidence,
                topTags: topTags,
                thoughtIndex: thoughtIndex
            )
            let themeConfidence: Double = topTag.value >= 3 ? 0.75 : (topTag.value == 2 ? 0.65 : 0.50)
            try await appendInsight(
                to: &insights,
                seenKeys: &seenInsightKeys,
                type: .topTheme,
                draftTitle: ReflectionTitleBuilder.titleForTopTags(topTags),
                draftSummary: ReflectionTitleBuilder.summaryForTopTags(topTags),
                evidenceThoughtIds: purifiedEvidence,
                confidence: themeConfidence,
                thoughtIndex: thoughtIndex
            )
        } else if !tagCounts.isEmpty {
            let evidence = thoughts.sorted(by: Self.stableThoughtOrdering).prefix(3).map(\.id)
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

        let clusteringThoughtIDs = thoughts
            .sorted(by: Self.stableThoughtOrdering)
            .prefix(Self.maxThoughtsForEmbeddingClustering)
            .map(\.id)
        let allEmbeddings = try await thoughtEmbeddingRepository.fetchEmbeddings(
            thoughtIds: clusteringThoughtIDs,
            model: nil
        )
        var vectorsByThoughtId: [String: [Float]] = [:]
        for embedding in allEmbeddings where thoughtIndex[embedding.thoughtId] != nil {
            vectorsByThoughtId[embedding.thoughtId] = embedding.vector
        }
        let embeddingsCoveringThoughts = vectorsByThoughtId.count
        let similarityRan = embeddingsCoveringThoughts >= 2
        #if DEBUG
        let relevantEmbeddingsSample = allEmbeddings.first(where: { thoughtIndex[$0.thoughtId] != nil })
        let embeddingEngineLabel = ReflectionPipelineDebugLogging.embeddingEngineLabel(forStoredModel: relevantEmbeddingsSample?.model)
        print("[Reflection] Reflection embedding engine: \(embeddingEngineLabel)")
        print("[Reflection] Reflection embedding dimensions: \(relevantEmbeddingsSample?.dimensions ?? 0)")
        print("[Reflection] Reflection clustering thought cap: \(Self.maxThoughtsForEmbeddingClustering)")
        print("[Reflection] Reflection clustering candidate thoughts: \(clusteringThoughtIDs.count)")
        print("[Reflection] Reflection thoughts with stored vectors (in timeframe): \(embeddingsCoveringThoughts)")
        print("[Reflection] Reflection similarity search used: \(similarityRan)")
        if similarityRan {
            let topScores = ReflectionPipelineDebugLogging.topCosineScores(vectorsByThoughtId: vectorsByThoughtId, limit: 5)
            print("[Reflection] Reflection top similarity scores (cosine): \(topScores.map { String(format: "%.3f", $0) }.joined(separator: ", "))")
        } else if embeddingsCoveringThoughts == 0 {
            print("[Reflection] Reflection embedding layer: insufficient vectors for cosine grouping in this window")
        }
        #endif
        let clusters = try await pipeline.runReflection {
            self.buildClusters(vectorsByThoughtId: vectorsByThoughtId, minSimilarity: 0.80)
        }
        #if DEBUG
        let clusterSizesSorted = clusters.map(\.count).sorted(by: >)
        print("[Reflection] Reflection clustering used: \(clusters.contains { $0.count >= 2 })")
        print("[Reflection] Reflection clusters found: \(clusters.count)")
        print("[Reflection] Reflection cluster sizes: \(clusterSizesSorted)")
        print("🪞 Reflection clusters found: \(clusters.count)")
        if !similarityRan {
            print("[Reflection] Reflection clustering source: rule-based/tags (embedding similarity grouping skipped)")
        }
        #endif
        if let largestCluster = clusters.max(by: { $0.count < $1.count }), largestCluster.count >= 2 {
            let evidenceIds = refinedClusterEvidence(
                from: largestCluster,
                vectorsByThoughtId: vectorsByThoughtId,
                thoughtIndex: thoughtIndex,
                minPairSimilarity: 0.70
            )
            if evidenceIds.count >= 2 {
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
            } else {
                #if DEBUG
                print("[Reflection] Reflection embedding cluster skipped: failed purity/similarity constraints")
                #endif
            }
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
            let evidence = Array(recurring.value).sorted().prefix(5).map { $0 }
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

        #if DEBUG
        let evidenceDistinctBeforeDedupe = Set(insights.flatMap(\.evidenceThoughtIds))
        print("[ReflectionCandidateDiversity] inputCount=\(generationCandidateInputCount)")
        print("[ReflectionCandidateDiversity] groupedThemes=\(Array(generationGroupedThemes).sorted())")
        print("[ReflectionCandidateDiversity] droppedBeforeModelCount=\(generationCandidateDroppedBeforeModelCount)")
        print("[Reflection] Reflection pre-dedupe card count: \(insights.count)")
        print("[Reflection] Reflection evidence candidate count (distinct IDs in draft cards): \(evidenceDistinctBeforeDedupe.count)")
        #endif
        insights = dedupeInsights(insights)
        insights = sortReflectionCards(insights, thoughtIndex: thoughtIndex)
        insights = finalRenderableInsights(from: insights, thoughtIndex: thoughtIndex)
        insights = Array(insights.prefix(3))
        try await memoryInsightRepository.replaceRecentInsights(insights)
        try await memoryInsightRepository.deleteOldInsights(before: Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date.distantPast)

        let pendingMemoryBuild = buildPendingMemoryDisplayIfNeeded(
            finalInsights: insights,
            thoughtCount: thoughts.count
        )

        #if DEBUG
        let evidenceDistinctFinal = Set(insights.flatMap(\.evidenceThoughtIds))
        print("[Reflection] Reflection evidence selected count (distinct IDs in final cards): \(evidenceDistinctFinal.count)")
        print("[Reflection] Reflection final card count: \(insights.count)")
        print("[Reflection] Reflection final titles: \(insights.map(\.title))")
        print("[Reflection] Reflection final insight types: \(insights.map(\.insightType.rawValue))")
        print("[Reflection] Reflection final evidence counts: \(insights.map(\.evidenceThoughtIds.count))")
        ReflectionPipelineDebugLogging.logGroundingForFinalCards(insights, thoughtIndex: thoughtIndex)
        print("🪞 Reflection insights generated: \(insights.count)")
        print("🪞 Reflection insight types: \(insights.map(\.insightType.rawValue))")
        if let p = pendingMemoryBuild {
            print("[ReflectionPending] pendingCardCreated=true")
            print("[ReflectionPending] pendingTitle=\(p.title)")
            print("[ReflectionPending] pendingReason=model_output_invalid")
            print("[ReflectionPending] pendingEvidenceCount=\(p.evidenceThoughtIds.count)")
            print("[ReflectionPending] completed=false")
        }
        print("[ReflectionRetry] retryScheduled=false")
        #endif

        let outcome = ReflectionInsightsGenerationOutcome(insights: insights, pendingMemoryBuild: pendingMemoryBuild)
        previousThoughtsRevision = thoughtsRevision
        previousOutcome = outcome
        return outcome
    }

    private static func stableThoughtOrdering(_ lhs: Thought, _ rhs: Thought) -> Bool {
        if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
        return lhs.id < rhs.id
    }

    private static let maxThoughtsForEmbeddingClustering = 300

    private func buildPendingMemoryDisplayIfNeeded(
        finalInsights: [MemoryInsight],
        thoughtCount: Int
    ) -> ReflectionPendingMemoryDisplay? {
        guard !ReflectionGenerationPolicy.enableReflectionFallbackCards else { return nil }
        guard generationAddedModelInsight == false else { return nil }
        guard thoughtCount >= 3 else { return nil }
        guard let ids = generationPendingEvidence, !ids.isEmpty else { return nil }
        return ReflectionPendingMemoryDisplay(
            title: "Your memory is taking shape",
            summary: "Neuroline is connecting your recent thoughts. Reflections will appear once a stronger pattern forms.",
            prompt: "Keep capturing what feels important. Your reflection will surface soon.",
            evidenceThoughtIds: ids
        )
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

    private func refinedClusterEvidence(
        from cluster: [String],
        vectorsByThoughtId: [String: [Float]],
        thoughtIndex: [String: Thought],
        minPairSimilarity: Float
    ) -> [String] {
        let capped = Array(cluster.prefix(5))
        var kept: [String] = []
        for id in capped {
            guard let vec = vectorsByThoughtId[id] else { continue }
            var passes = true
            for existing in kept {
                guard let ev = vectorsByThoughtId[existing] else { continue }
                let sim = EmbeddingMath.cosineSimilarity(vec, ev)
                if sim < minPairSimilarity {
                    passes = false
                    break
                }
            }
            if passes { kept.append(id) }
        }
        if kept.count == 2 {
            guard let t0 = thoughtIndex[kept[0]], let t1 = thoughtIndex[kept[1]] else { return [] }
            let themes0 = ReflectionModelOutputQuality.detectThoughtThemes(t0.content)
            let themes1 = ReflectionModelOutputQuality.detectThoughtThemes(t1.content)
            let sharedTheme = !themes0.intersection(themes1).isEmpty
            let kw0 = ReflectionModelOutputQuality.extractMeaningfulKeywords(from: t0.content)
            let kw1 = ReflectionModelOutputQuality.extractMeaningfulKeywords(from: t1.content)
            let sharedKeyword = !kw0.intersection(kw1).isEmpty
            if !sharedTheme && !sharedKeyword {
                return []
            }
        }
        return Array(kept.prefix(4))
    }

    private func purifyTopThemeEvidence(
        candidateEvidence: [String],
        topTags: [String],
        thoughtIndex: [String: Thought]
    ) -> [String] {
        let preferred = candidateEvidence.filter { id in
            guard let thought = thoughtIndex[id] else { return false }
            let tags = Set(thought.tags.map { $0.lowercased() })
            if !tags.intersection(Set(topTags)).isEmpty { return true }
            let detected = ReflectionModelOutputQuality.detectThoughtThemes(thought.content)
            if topTags.contains("rest"), detected.contains("rest") { return true }
            if topTags.contains("family"), detected.contains("family") { return true }
            if topTags.contains("morning") || topTags.contains("routine"), detected.contains("morningRhythm") { return true }
            if topTags.contains("work") || topTags.contains("career"), detected.contains("productClarity") { return true }
            return false
        }
        let chosen = preferred.isEmpty ? candidateEvidence : preferred
        return Array(chosen.prefix(5))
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
        if !ReflectionInsightValidator.isValidTitle(insight.title, summary: insight.summary, type: insight.insightType) {
            return true
        }
        let segments = insight.summary
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if segments.isEmpty { return true }
        return segments.contains { !ReflectionInsightValidator.isValidSummary($0, type: insight.insightType) }
    }

    private func sanitizedInsightIfNeeded(
        type: MemoryInsightType,
        title: String,
        summary: String,
        evidenceThoughts: [Thought]
    ) -> (String, String) {
        let cleanTitle = ReflectionInsightValidator.cleanTitle(title)
        let cleanSummary = summary.contains("\n\n")
            ? ReflectionInsightValidator.cleanSummaryPreservingParagraphBreaks(summary)
            : ReflectionInsightValidator.cleanSummary(summary)
        let valid = ReflectionInsightValidator.isValidTitle(cleanTitle, summary: cleanSummary, type: type)
            && ReflectionInsightValidator.isValidSummary(cleanSummary, type: type)
        if valid && ReflectionTitleBuilder.isMechanicalTagTitle(cleanTitle) {
            return (cleanTitle, cleanSummary)
        }
        if valid {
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

    private func recordPendingEvidence(_ evidenceThoughtIds: [String]) {
        if generationPendingEvidence == nil {
            generationPendingEvidence = evidenceThoughtIds
        }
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
        let stableEvidenceThoughtIds = evidenceThoughtIds
            .compactMap { thoughtIndex[$0] }
            .sorted(by: Self.stableThoughtOrdering)
            .map(\.id)
        #if DEBUG
        print("[ReflectionEvidence] deterministicSelection=true")
        print("[ReflectionEvidence] selectedEvidenceIDs=\(stableEvidenceThoughtIds.joined(separator: ","))")
        print("[ReflectionEvidence] evidenceOrderStable=true")
        #endif
        generationCandidateInputCount += 1
        guard !stableEvidenceThoughtIds.isEmpty else {
            #if DEBUG
            print("[Reflection] Reflection card rejected reason: empty_evidence type=\(type.rawValue)")
            #endif
            return
        }
        guard isStrongEnoughForInsight(type: type, evidenceCount: stableEvidenceThoughtIds.count) else {
            #if DEBUG
            print("[Reflection] Reflection card rejected reason: insufficient_evidence_for_type type=\(type.rawValue) count=\(evidenceThoughtIds.count)")
            #endif
            return
        }

        let dominantTheme = dominantThemeForEvidence(stableEvidenceThoughtIds, thoughtIndex: thoughtIndex)
        generationGroupedThemes.insert(dominantTheme)
        if shouldSkipDuplicateThemeCandidate(
            type: type,
            dominantTheme: dominantTheme,
            evidenceThoughtIds: stableEvidenceThoughtIds
        ) {
            generationCandidateDroppedBeforeModelCount += 1
            #if DEBUG
            print("[ReflectionCandidateDiversity] droppedReason=same_dominant_theme")
            print("[ReflectionModel] skippedBeforeModel=true reason=duplicate_theme_candidate")
            #endif
            return
        }

        if !ReflectionGenerationPolicy.enableReflectionFallbackCards {
            let providerName = ReflectionGenerationConfig.current.provider.rawValue
            let blocked = ReflectionSessionRetryGate.isBlocked(
                evidenceThoughtIds: stableEvidenceThoughtIds,
                providerName: providerName
            )
            #if DEBUG
            print("[ReflectionRetry] retryScheduled=false")
            print("[ReflectionRetry] sameEvidenceRetryBlocked=\(blocked)")
            #endif
            if blocked {
                recordPendingEvidence(stableEvidenceThoughtIds)
                return
            }
        }

        let insight: MemoryInsight
        do {
            insight = try await makeRefinedInsight(
                type: type,
                draftTitle: draftTitle,
                draftSummary: draftSummary,
                evidenceThoughtIds: stableEvidenceThoughtIds,
                confidence: confidence,
                thoughtIndex: thoughtIndex
            )
        } catch let failed as ReflectionModelPathFailedError {
            ReflectionSessionRetryGate.registerFailure(
                for: failed.evidenceThoughtIds,
                providerName: ReflectionGenerationConfig.current.provider.rawValue
            )
            recordPendingEvidence(failed.evidenceThoughtIds)
            #if DEBUG
            print("[Reflection] reflectionCardAccepted=false")
            print("[Reflection] rejectionReason=model_failed_no_fallback")
            #endif
            return
        }

        if hasInvalidText(insight) {
            #if DEBUG
            print("[Reflection] Reflection card rejected reason: insight text failed validation title_len=\(insight.title.count) summary_len=\(insight.summary.count)")
            print("[Reflection] reflectionCardAccepted=false")
            print("[Reflection] rejectionReason=model_failed_no_fallback")
            #endif
            if ReflectionGenerationPolicy.enableReflectionFallbackCards {
                let salvage = salvagedEvidenceFallbackInsight(
                    type: type,
                    evidenceThoughtIds: stableEvidenceThoughtIds,
                    draftTitle: insight.title.isEmpty ? draftTitle : insight.title,
                    draftSummary: insight.summary.isEmpty ? draftSummary : insight.summary,
                    confidence: confidence,
                    thoughtIndex: thoughtIndex,
                    excludedNormalizedTitles: Set(insights.map { $0.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
                )
                guard let salvage else {
                    #if DEBUG
                    print("[Reflection] Reflection fallback card created: false (no salvage path)")
                    #endif
                    return
                }
                #if DEBUG
                print("[Reflection] Reflection fallback card created: true")
                print("[Reflection] Reflection fallback title: \(salvage.title)")
                #endif
                let salvageKey = "\(type.rawValue)|\(salvage.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))"
                guard !seenKeys.contains(salvageKey) else {
                    #if DEBUG
                    print("[Reflection] Reflection card dropped dedupe-stage reason: salvage_key_already_seen \(salvageKey)")
                    #endif
                    return
                }
                seenKeys.insert(salvageKey)
                insights.append(salvage)
                #if DEBUG
                print("[Reflection] Reflection card appended to draft: true (fallback salvage)")
                print("[Reflection] Reflection draft card count after append: \(insights.count)")
                #endif
                return
            }
            ReflectionSessionRetryGate.registerFailure(
                for: stableEvidenceThoughtIds,
                providerName: ReflectionGenerationConfig.current.provider.rawValue
            )
            recordPendingEvidence(stableEvidenceThoughtIds)
            return
        }

        let dedupeKey = "\(type.rawValue)|\(insight.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))"
        guard !seenKeys.contains(dedupeKey) else {
            #if DEBUG
            print("[Reflection] Reflection card dropped dedupe-stage reason: duplicate_key_early \(dedupeKey)")
            #endif
            return
        }
        seenKeys.insert(dedupeKey)
        insights.append(insight)
        registerThemeSelection(
            type: type,
            dominantTheme: dominantTheme,
            evidenceThoughtIds: stableEvidenceThoughtIds
        )
        generationAddedModelInsight = true
        generationPendingEvidence = nil
        #if DEBUG
        print("[ReflectionCandidateDiversity] keptInsightType=\(type.rawValue)")
        print("[ReflectionCandidateDiversity] keptDominantTheme=\(dominantTheme)")
        print("[Reflection] reflectionCardAccepted=true")
        print("[Reflection] Reflection card appended to draft: true")
        print("[Reflection] Reflection fallback card created: false (model/refine path accepted)")
        print("[Reflection] Reflection draft card count after append: \(insights.count)")
        #endif
    }

    /// When refined text fails final validation, synthesize an evidence-grounded card so Reflection never empties wrongly.
    private func salvagedEvidenceFallbackInsight(
        type: MemoryInsightType,
        evidenceThoughtIds: [String],
        draftTitle: String,
        draftSummary: String,
        confidence: Double,
        thoughtIndex: [String: Thought],
        excludedNormalizedTitles: Set<String>
    ) -> MemoryInsight? {
        let evid = evidenceThoughtIds.compactMap { thoughtIndex[$0] }
        guard !evid.isEmpty else { return nil }
        let draft = ReflectionTitleBuilder.evidenceAwareFallbackDraft(
            type: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            evidenceThoughts: evid,
            excludedNormalizedTitles: excludedNormalizedTitles
        )
        let sanitized = sanitizedInsightIfNeeded(
            type: type,
            title: draft.title,
            summary: draft.summary,
            evidenceThoughts: evid
        )
        var titleOut = sanitized.0
        var summaryOut = sanitized.1
        func make(_ t: String, _ s: String) -> MemoryInsight {
            MemoryInsight(
                id: UUID().uuidString,
                insightType: type,
                title: t,
                summary: s,
                evidenceThoughtIds: evidenceThoughtIds,
                confidence: confidence,
                createdAt: Date()
            )
        }
        var insight = make(titleOut, summaryOut)
        if hasInvalidText(insight) {
            titleOut = "A few thoughts are connected"
            summaryOut = "Several recent memories touch related themes worth revisiting."
            insight = make(titleOut, summaryOut)
        }
        if hasInvalidText(insight) {
            #if DEBUG
            print("[Reflection] Reflection fallback card created: false (salvage validator still rejected)")
            #endif
            return nil
        }
        return insight
    }

    private func dedupeInsights(_ insights: [MemoryInsight]) -> [MemoryInsight] {
        #if DEBUG
        let dedupeInputCount = insights.count
        #endif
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
                #if DEBUG
                print("[Reflection] Reflection card dropped during dedupe reason: similarity_merge kept=\(candidateScore > currentScore ? "incoming" : "existing") titles=\(candidate.title) vs \(current.title)")
                #endif
                if candidateScore > currentScore {
                    output[index] = candidate
                }
                removedCount += 1
            } else {
                output.append(candidate)
            }
        }
        #if DEBUG
        print("[Reflection] Reflection dedupe input count: \(dedupeInputCount)")
        print("[Reflection] Reflection dedupe removed count: \(removedCount)")
        print("🪞 Reflection dedupe removed count: \(removedCount)")
        #endif
        return output
    }

    private func finalRenderableInsights(
        from insights: [MemoryInsight],
        thoughtIndex: [String: Thought]
    ) -> [MemoryInsight] {
        #if DEBUG
        print("[ReflectionRenderGate] inputCount=\(insights.count)")
        #endif
        var droppedReasons: [String] = []

        // 1) Drop cards that fail final renderability checks.
        let renderable = insights.filter { card in
            let result = renderabilityResult(card, allCards: insights, thoughtIndex: thoughtIndex)
            if !result.isRenderable {
                let reason = result.reason ?? "unknown"
                droppedReasons.append(reason)
                #if DEBUG
                print("[ReflectionRenderGate] dropped=true reason=\(reason) title=\(card.title)")
                #endif
            }
            return result.isRenderable
        }

        // 2) Deduplicate by normalized title + overlap with deterministic winner choice.
        var output: [MemoryInsight] = []
        for card in renderable {
            if let idx = output.firstIndex(where: { existing in
                let sameTitle = normalizedRenderTitle(existing.title) == normalizedRenderTitle(card.title)
                let similarTitle = titleEditDistance(normalizedRenderTitle(existing.title), normalizedRenderTitle(card.title)) <= 2
                let overlap = evidenceOverlapRatio(existing.evidenceThoughtIds, card.evidenceThoughtIds)
                return sameTitle || ((sameTitle || similarTitle) && overlap >= 0.60)
            }) {
                let existing = output[idx]
                let kept = betterCardBetween(existing, card, thoughtIndex: thoughtIndex)
                let dropped = kept.id == existing.id ? card : existing
                output[idx] = kept
                let sameTitle = normalizedRenderTitle(existing.title) == normalizedRenderTitle(card.title)
                let overlap = evidenceOverlapRatio(existing.evidenceThoughtIds, card.evidenceThoughtIds)
                let dedupeReason = sameTitle ? "duplicate_title" : (overlap >= 0.60 ? "evidence_overlap" : "duplicate_title")
                #if DEBUG
                print("[ReflectionDedupe] duplicateTitle=\(normalizedRenderTitle(card.title))")
                print("[ReflectionDedupe] evidenceOverlap=\(String(format: "%.2f", overlap))")
                print("[ReflectionDedupe] keptTitle=\(kept.title)")
                print("[ReflectionDedupe] droppedTitle=\(dropped.title)")
                print("[ReflectionDedupe] reason=\(dedupeReason)")
                #endif
                droppedReasons.append(dedupeReason)
            } else {
                output.append(card)
            }
        }

        output = sortReflectionCards(output, thoughtIndex: thoughtIndex)
        let noDuplicates = Set(output.map { normalizedRenderTitle($0.title) }).count == output.count
        let allGrounded = output.allSatisfy { finalGroundingPassed(for: $0, thoughtIndex: thoughtIndex) }
        #if DEBUG
        print("[ReflectionRenderGate] droppedCount=\(max(0, insights.count - output.count))")
        print("[ReflectionRenderGate] droppedReasons=\(droppedReasons)")
        print("[ReflectionRenderGate] outputCount=\(output.count)")
        print("[ReflectionRenderGate] noDuplicateTitles=\(noDuplicates)")
        print("[ReflectionRenderGate] allGroundingPassed=\(allGrounded)")
        #endif
        return output
    }

    private func renderabilityResult(
        _ card: MemoryInsight,
        allCards: [MemoryInsight],
        thoughtIndex: [String: Thought]
    ) -> RenderabilityResult {
        guard ReflectionGenerationPolicy.enableReflectionFallbackCards == false else {
            return RenderabilityResult(isRenderable: false, reason: "not_completed_with_model")
        }
        let title = card.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = card.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return RenderabilityResult(isRenderable: false, reason: "empty_title") }
        guard !summary.isEmpty else { return RenderabilityResult(isRenderable: false, reason: "empty_summary") }
        if ReflectionInsightValidator.isOverlyGenericTitle(title) {
            return RenderabilityResult(isRenderable: false, reason: "weak_title")
        }
        guard !card.evidenceThoughtIds.isEmpty else {
            return RenderabilityResult(isRenderable: false, reason: "missing_evidence")
        }
        let parts = summary.components(separatedBy: "\n\n").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return RenderabilityResult(isRenderable: false, reason: "weak_summary") }
        guard parts.count >= 2 else { return RenderabilityResult(isRenderable: false, reason: "empty_prompt") } // summary + prompt
        if ReflectionModelOutputQuality.isWeakReflectionSummary(parts[0]) {
            return RenderabilityResult(isRenderable: false, reason: "weak_summary")
        }
        let prompt = parts.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if prompt.isEmpty { return RenderabilityResult(isRenderable: false, reason: "empty_prompt") }
        if ReflectionModelOutputQuality.isWeakReflectionPrompt(prompt) {
            return RenderabilityResult(isRenderable: false, reason: "weak_prompt")
        }
        guard finalGroundingPassed(for: card, thoughtIndex: thoughtIndex) else {
            return RenderabilityResult(isRenderable: false, reason: "final_grounding_failed")
        }
        let normalized = normalizedRenderTitle(title)
        let sameTitleCards = allCards.filter { normalizedRenderTitle($0.title) == normalized }
        if sameTitleCards.count <= 1 { return RenderabilityResult(isRenderable: true, reason: nil) }
        let best = sameTitleCards.max { lhs, rhs in
            betterCardBetween(lhs, rhs, thoughtIndex: thoughtIndex).id == rhs.id
        }
        if best?.id != card.id {
            return RenderabilityResult(isRenderable: false, reason: "duplicate_title")
        }
        return RenderabilityResult(isRenderable: true, reason: nil)
    }

    private func finalGroundingPassed(for card: MemoryInsight, thoughtIndex: [String: Thought]) -> Bool {
        let evidenceTexts = card.evidenceThoughtIds.compactMap { thoughtIndex[$0]?.content }
        guard !evidenceTexts.isEmpty else { return false }
        let parts = card.summary.components(separatedBy: "\n\n")
        let summary = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? card.summary
        let reflect = parts.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return ReflectionModelOutputQuality.hasMeaningfulEvidenceGrounding(
            title: card.title,
            summary: summary,
            reflect: reflect,
            evidenceTexts: evidenceTexts
        ) || ReflectionModelOutputQuality.hasThemeGrounding(
            title: card.title,
            summary: summary,
            reflect: reflect,
            evidenceTexts: evidenceTexts
        )
    }

    private func betterCardBetween(
        _ lhs: MemoryInsight,
        _ rhs: MemoryInsight,
        thoughtIndex: [String: Thought]
    ) -> MemoryInsight {
        let lhsGrounded = finalGroundingPassed(for: lhs, thoughtIndex: thoughtIndex)
        let rhsGrounded = finalGroundingPassed(for: rhs, thoughtIndex: thoughtIndex)
        if lhsGrounded != rhsGrounded { return lhsGrounded ? lhs : rhs }
        if lhs.evidenceThoughtIds.count != rhs.evidenceThoughtIds.count {
            return lhs.evidenceThoughtIds.count > rhs.evidenceThoughtIds.count ? lhs : rhs
        }
        let priority: [MemoryInsightType: Int] = [
            .topTheme: 0,
            .connectedThread: 1,
            .recurringPattern: 2,
            .unfinishedLoop: 3,
            .gentleReminder: 4,
            .embeddingCluster: 5
        ]
        let p0 = priority[lhs.insightType] ?? Int.max
        let p1 = priority[rhs.insightType] ?? Int.max
        if p0 != p1 { return p0 < p1 ? lhs : rhs }
        let unique0 = Set(lhs.evidenceThoughtIds).count
        let unique1 = Set(rhs.evidenceThoughtIds).count
        if unique0 != unique1 { return unique0 > unique1 ? lhs : rhs }
        let newest0 = lhs.evidenceThoughtIds.compactMap { thoughtIndex[$0]?.createdAt }.max() ?? .distantPast
        let newest1 = rhs.evidenceThoughtIds.compactMap { thoughtIndex[$0]?.createdAt }.max() ?? .distantPast
        if newest0 != newest1 { return newest0 > newest1 ? lhs : rhs }
        let k0 = "\(lhs.insightType.rawValue)|\(normalizedRenderTitle(lhs.title))|\(lhs.evidenceThoughtIds.sorted().joined(separator: ","))"
        let k1 = "\(rhs.insightType.rawValue)|\(normalizedRenderTitle(rhs.title))|\(rhs.evidenceThoughtIds.sorted().joined(separator: ","))"
        return k0 <= k1 ? lhs : rhs
    }

    private func normalizedRenderTitle(_ title: String) -> String {
        title.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func shouldSkipDuplicateThemeCandidate(
        type: MemoryInsightType,
        dominantTheme: String,
        evidenceThoughtIds: [String]
    ) -> Bool {
        guard let existing = generationThemeSelections[dominantTheme] else { return false }
        let newScore = candidateDiversityScore(type: type, evidenceThoughtIds: evidenceThoughtIds)
        let overlap = evidenceOverlapRatio(existing.evidenceThoughtIds, evidenceThoughtIds)
        if overlap >= 0.60 {
            return true
        }
        return newScore <= existing.score
    }

    private func registerThemeSelection(
        type: MemoryInsightType,
        dominantTheme: String,
        evidenceThoughtIds: [String]
    ) {
        let score = candidateDiversityScore(type: type, evidenceThoughtIds: evidenceThoughtIds)
        if let current = generationThemeSelections[dominantTheme], current.score >= score {
            return
        }
        generationThemeSelections[dominantTheme] = CandidateThemeSelection(
            theme: dominantTheme,
            evidenceThoughtIds: evidenceThoughtIds,
            score: score,
            insightType: type
        )
    }

    private func candidateDiversityScore(type: MemoryInsightType, evidenceThoughtIds: [String]) -> Double {
        let typePriority: [MemoryInsightType: Int] = [
            .unfinishedLoop: 0,
            .connectedThread: 1,
            .topTheme: 2,
            .embeddingCluster: 3,
            .recurringPattern: 4,
            .gentleReminder: 5
        ]
        let rank = Double(typePriority[type] ?? Int.max)
        return Double(evidenceThoughtIds.count) * 10.0 - rank
    }

    private func dominantThemeForEvidence(_ evidenceThoughtIds: [String], thoughtIndex: [String: Thought]) -> String {
        let evid = evidenceThoughtIds.compactMap { thoughtIndex[$0] }
        let joined = evid.map(\.content).joined(separator: " ").lowercased()

        if joined.contains("drive") || joined.contains("driving") || joined.contains("car") || joined.contains("long drive") {
            return "driving"
        }
        if joined.contains("birthday") {
            return "birthday"
        }
        if joined.contains("friend") || joined.contains("friends") || joined.contains("visiting") || joined.contains("tomorrow") || joined.contains("rayeef") {
            return "socialPlans"
        }
        if joined.contains("plan") || joined.contains("planning") || joined.contains("next week") || joined.contains("should i do") {
            return "planning"
        }

        let counts = evid.flatMap { ReflectionModelOutputQuality.detectThoughtThemes($0.content) }
            .reduce(into: [String: Int]()) { partial, theme in partial[theme, default: 0] += 1 }
        return counts.max(by: { $0.value < $1.value })?.key ?? "unknown"
    }

    private func sortReflectionCards(
        _ cards: [MemoryInsight],
        thoughtIndex: [String: Thought]
    ) -> [MemoryInsight] {
        let priority: [MemoryInsightType: Int] = [
            .recurringPattern: 0,
            .topTheme: 1,
            .embeddingCluster: 2,
            .connectedThread: 3,
            .gentleReminder: 4,
            .unfinishedLoop: 5
        ]
        let sorted = cards.sorted { lhs, rhs in
            let p0 = priority[lhs.insightType] ?? Int.max
            let p1 = priority[rhs.insightType] ?? Int.max
            if p0 != p1 { return p0 < p1 }
            if lhs.evidenceThoughtIds.count != rhs.evidenceThoughtIds.count {
                return lhs.evidenceThoughtIds.count > rhs.evidenceThoughtIds.count
            }
            let theme0 = inferredTheme(lhs).rawValue
            let theme1 = inferredTheme(rhs).rawValue
            if theme0 != theme1 { return theme0 < theme1 }
            let newest0 = lhs.evidenceThoughtIds.compactMap { thoughtIndex[$0]?.createdAt }.max() ?? .distantPast
            let newest1 = rhs.evidenceThoughtIds.compactMap { thoughtIndex[$0]?.createdAt }.max() ?? .distantPast
            if newest0 != newest1 { return newest0 > newest1 }
            let fallbackKey0 = "\(lhs.insightType.rawValue)|\(normalizedTitle(lhs.title))|\(lhs.evidenceThoughtIds.sorted().joined(separator: ","))"
            let fallbackKey1 = "\(rhs.insightType.rawValue)|\(normalizedTitle(rhs.title))|\(rhs.evidenceThoughtIds.sorted().joined(separator: ","))"
            return fallbackKey0 < fallbackKey1
        }
        #if DEBUG
        print("[ReflectionOrdering] deterministicSortApplied=true")
        let orderKeys = sorted.map { "\($0.insightType.rawValue)|\($0.evidenceThoughtIds.count)|\(normalizedTitle($0.title))" }
        print("[ReflectionOrdering] finalOrderKeys=\(orderKeys.joined(separator: " || "))")
        #endif
        return sorted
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
        let refined: MemoryInsightDraft
        do {
            refined = try await summaryService.refineInsight(
                type: type,
                draftTitle: rethemed.0,
                draftSummary: rethemed.1,
                evidenceThoughts: evidenceThoughts,
                refreshMode: generationRefreshMode
            )
        } catch let failed as ReflectionModelPathFailedError {
            throw failed
        } catch {
            if !ReflectionGenerationPolicy.enableReflectionFallbackCards {
                throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughtIds)
            }
            throw error
        }

        if !ReflectionGenerationPolicy.enableReflectionFallbackCards,
           refined.engine != .llamaLocal,
           refined.engine != .appleFoundation {
            throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughtIds)
        }

        #if DEBUG
        print("[Reflection] Reflection card refined type=\(type.rawValue) engine=\(refined.engine.rawValue) evidence IDs=\(evidenceThoughtIds)")
        print("🪞 Reflection summary engine: \(refined.engine.rawValue)")
        print("🪞 Reflection SmolLM2 used: \(refined.engine == .llamaLocal)")
        print("[ReflectionModel] modelCardAccepted=true")
        print("[ReflectionModel] refinementPath=model-provider")
        print("[ReflectionModel] fallbackContentUsed=false")
        #endif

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
