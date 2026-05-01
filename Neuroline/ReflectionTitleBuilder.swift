import Foundation

enum ReflectionTitleBuilder {
    private static let mechanicalTagWords: Set<String> = [
        "thought", "reflection", "reminder", "idea", "decision", "intention",
        "family", "rest", "energy", "clarity", "walking", "work", "career",
        "startup", "creativity", "health", "money", "focus", "routine", "sleep",
        "misc", "random", "note", "and"
    ]

    static func titleForTopTags(_ tags: [String]) -> String {
        let normalized = tags.map { $0.lowercased() }
        return dynamicTitleFromSignals(tags: normalized, repeatedWords: [], evidenceCount: max(2, normalized.count))
    }

    static func summaryForTopTags(_ tags: [String]) -> String {
        let normalized = tags.map { $0.lowercased() }
        return dynamicSummaryFromSignals(tags: normalized, repeatedWords: [], snippets: [], evidenceCount: max(2, normalized.count))
    }

    private static func has(_ tags: [String], _ words: String...) -> Bool {
        words.contains { tags.contains($0) }
    }

    static func isMechanicalTagTitle(_ title: String) -> Bool {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return true }
        let words = cleaned.lowercased().split { !$0.isLetter }.map(String.init).filter { !$0.isEmpty }
        guard !words.isEmpty else { return true }
        let knownCount = words.filter { mechanicalTagWords.contains($0) }.count
        let mostlyKnownTags = Double(knownCount) / Double(words.count) >= 0.7
        let repeatedAnd = cleaned.components(separatedBy: " And ").count >= 3 || cleaned.components(separatedBy: " and ").count >= 3
        return repeatedAnd || mostlyKnownTags
    }

    /// Fallback when LlamaReflectionSummaryService parsing fails entirely; summarizes real evidence cues.
    /// Prefer valid model `draftTitle` / `draftSummary` before any keyword-based titles. `excludedNormalizedTitles` avoids repeating titles already on other draft cards.
    static func evidenceAwareFallbackDraft(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought],
        excludedNormalizedTitles: Set<String>? = nil
    ) -> (title: String, summary: String) {
        let tags = evidenceThoughts.flatMap(\.tags).map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let blobs = evidenceThoughts.map(\.content).joined(separator: " ").lowercased()
        let salt = stableSalt(tags: tags, thoughtIds: evidenceThoughts.map(\.id))

        #if DEBUG
        let dtPreview = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        print("[Reflection] Reflection model draft title: \(ReflectionPipelineDebugLogging.safePreview(dtPreview, maxLength: 100))")
        print("[Reflection] Reflection model draft summary preview: \(ReflectionPipelineDebugLogging.safePreview(draftSummary, maxLength: 100))")
        #endif

        if let model = validatedModelDraft(
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            type: type,
            excludedNormalizedTitles: excludedNormalizedTitles
        ) {
            #if DEBUG
            print("[Reflection] Reflection model draft accepted: true")
            print("[Reflection] Reflection fallback path used: model")
            print("[Reflection] Reflection fallback title returned: \(model.title)")
            #endif
            return model
        }

        if let signal = dynamicSignalFallback(
            tags: tags,
            blobs: blobs,
            evidenceThoughts: evidenceThoughts,
            salt: salt
        ) {
            #if DEBUG
            print("[Reflection] Reflection fallback path used: dynamicSignal")
            print("[Reflection] Reflection fallback title returned: \(signal.title)")
            #endif
            if ReflectionInsightValidator.isValidTitle(signal.title, summary: signal.summary, type: type),
               ReflectionInsightValidator.isValidSummary(signal.summary, type: type) {
                return signal
            }
            #if DEBUG
            print("[Reflection] Reflection fallback signal pair failed validation; continuing to generic dynamic")
            #endif
        }

        let generic = genericMixedOrGentleFallback(evidenceThoughts: evidenceThoughts, salt: salt)
        #if DEBUG
        print("[Reflection] Reflection fallback path used: generic")
        print("[Reflection] Reflection fallback title returned: \(generic.title)")
        #endif
        if ReflectionInsightValidator.isValidTitle(generic.title, summary: generic.summary, type: type),
           ReflectionInsightValidator.isValidSummary(generic.summary, type: type) {
            return generic
        }

        let dynamicTitle = dynamicTitleFromSignals(tags: tags, repeatedWords: [], evidenceCount: evidenceThoughts.count)
        let snippets = evidenceThoughts.map(\.content)
        let dynamicSummary = dynamicSummaryFromSignals(
            tags: tags,
            repeatedWords: [],
            snippets: snippets,
            evidenceCount: evidenceThoughts.count
        )
        #if DEBUG
        print("[Reflection] Reflection fallback path used: generic_dynamic_last_resort")
        print("[Reflection] Reflection fallback title returned: \(dynamicTitle)")
        #endif
        return (dynamicTitle, dynamicSummary)
    }

    private static func stableSalt(tags: [String], thoughtIds: [String]) -> String {
        tags.sorted().joined(separator: ",") + "|" + thoughtIds.sorted().joined(separator: ",")
    }

    private static func modelDraftNormalizedTitle(_ title: String) -> String {
        title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Picks a stable variant per cluster so repeated Reflection runs do not always show identical fallback titles.
    private static func variationPick(from options: [String], salt: String, discriminator: String) -> String {
        guard let first = options.first else { return "" }
        guard options.count > 1 else { return first }
        var hasher = Hasher()
        hasher.combine(salt)
        hasher.combine(discriminator)
        let raw = hasher.finalize()
        let idx = options.count > 0 ? abs(raw % options.count) : 0
        return options[idx]
    }

    private static func validatedModelDraft(
        draftTitle: String,
        draftSummary: String,
        type: MemoryInsightType,
        excludedNormalizedTitles: Set<String>?
    ) -> (title: String, summary: String)? {
        let dt = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let ds = draftSummary.trimmingCharacters(in: .whitespacesAndNewlines)

        if dt.isEmpty {
            logModelDraftRejected(reason: "empty_title")
            return nil
        }
        if ds.isEmpty {
            logModelDraftRejected(reason: "empty_summary")
            return nil
        }
        if ReflectionInsightValidator.looksLikePromptEcho(dt) || ReflectionInsightValidator.looksLikePromptEcho(ds) {
            logModelDraftRejected(reason: "prompt_echo")
            return nil
        }
        let loweredSummary = ds.lowercased()
        if loweredSummary.contains("one calm grounded sentence")
            || loweredSummary.contains("calm grounded sentence")
            || dt.lowercased().contains("short specific title") {
            logModelDraftRejected(reason: "placeholder_or_prompt_fragment")
            return nil
        }
        if let excluded = excludedNormalizedTitles, excluded.contains(modelDraftNormalizedTitle(dt)) {
            logModelDraftRejected(reason: "duplicate_title_already_used")
            return nil
        }
        guard ReflectionInsightValidator.isValidTitle(dt, summary: ds, type: type) else {
            logModelDraftRejected(reason: "invalid_title_or_title_summary_pair")
            return nil
        }
        guard ReflectionInsightValidator.isValidSummary(ds, type: type) else {
            logModelDraftRejected(reason: "invalid_summary")
            return nil
        }
        if isMechanicalTagTitle(dt) {
            logModelDraftRejected(reason: "mechanical_tag_title")
            return nil
        }
        if ReflectionInsightValidator.isOverlyGenericTitle(dt) && !ReflectionInsightValidator.containsMeaningfulThemeWord(ds) {
            logModelDraftRejected(reason: "overly_generic_title_without_substantive_summary")
            return nil
        }
        return (dt, ds)
    }

    private static func logModelDraftRejected(reason: String) {
        #if DEBUG
        print("[Reflection] Reflection model draft accepted: false")
        print("[Reflection] Reflection model draft rejection reason: \(reason)")
        #endif
    }

    /// Keyword-assisted titles only when the model draft is unusable. Titles are varied by cluster salt to reduce repetition.
    private static func dynamicSignalFallback(
        tags: [String],
        blobs: String,
        evidenceThoughts: [Thought],
        salt: String
    ) -> (title: String, summary: String)? {
        func blobHas(any words: String...) -> Bool {
            words.contains { blobs.contains($0) || tags.contains { $0.contains($0) } }
        }

        if blobHas(any: "parent", "family", "mom", "dad") || tags.contains(where: { $0.contains("family") }) {
            let titles = [
                "Family reminders are resurfacing",
                "Family check-ins keep returning",
                "A thread around family",
                "Family has become a recurring theme",
            ]
            let leads = ["Family", "Family reminders", "Family check-ins", "Home and family"]
            let title = variationPick(from: titles, salt: salt, discriminator: "fam_title")
            let lead = variationPick(from: leads, salt: salt, discriminator: "fam_lead")
            return (title, enumeratedEvidenceSummary(evidenceThoughts: evidenceThoughts, lead: lead))
        }

        if blobHas(any: "tired", "rest", "slow", "energy", "sleep", "pause", "recovery")
            || tags.contains(where: { ["rest", "energy", "sleep", "recovery"].contains($0) }) {
            let titles = [
                "Rest keeps returning",
                "Energy and pacing keep showing up",
                "A thread around slowing down",
                "Recovery is becoming visible",
            ]
            let leads = ["Rest and pacing", "Rest", "Energy and recovery", "Slowing down"]
            let title = variationPick(from: titles, salt: salt, discriminator: "rest_title")
            let lead = variationPick(from: leads, salt: salt, discriminator: "rest_lead")
            return (title, enumeratedEvidenceSummary(evidenceThoughts: evidenceThoughts, lead: lead))
        }

        if blobHas(any: "work", "job", "recruiter", "follow-up", "follow up", "pending", "deadline") {
            let titles = [
                "Work follow-ups are clustering",
                "Pending work keeps returning",
                "A thread around follow-ups",
                "Work reminders keep surfacing",
            ]
            let leads = ["Work items", "Follow-ups", "Work and deadlines", "Open tasks"]
            let title = variationPick(from: titles, salt: salt, discriminator: "work_title")
            let lead = variationPick(from: leads, salt: salt, discriminator: "work_lead")
            return (title, enumeratedEvidenceSummary(evidenceThoughts: evidenceThoughts, lead: lead))
        }

        return nil
    }

    private static func genericMixedOrGentleFallback(evidenceThoughts: [Thought], salt: String) -> (title: String, summary: String) {
        if evidenceThoughts.count >= 2 {
            let titles = [
                "A few thoughts are connected",
                "A small pattern is forming",
                "Several memories are starting to link",
            ]
            let title = variationPick(from: titles, salt: salt, discriminator: "mixed")
            return (title, enumeratedEvidenceSummary(evidenceThoughts: evidenceThoughts, lead: ""))
        }
        return ("A gentle pattern is forming", "A handful of memories seem loosely related.")
    }

    private static func enumeratedEvidenceSummary(evidenceThoughts: [Thought], lead: String) -> String {
        let ignoreTags: Set<String> = [
            "thought", "reflection", "reminder", "idea", "decision", "intention",
            "note", "misc", "random"
        ]
        var labels: [String] = []
        let tagLabels = evidenceThoughts
            .flatMap(\.tags)
            .map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !ignoreTags.contains($0) }
        labels.append(contentsOf: Array(Set(tagLabels)).sorted().prefix(4))

        if labels.isEmpty {
            labels.append(contentsOf: gistWords(from: Array(evidenceThoughts.prefix(8))))
        }

        if labels.count >= 2 {
            let body = labels.prefix(5).joined(separator: ", ")
            if lead.isEmpty {
                return "Several recent thoughts mention \(body)."
            }
            return "\(lead) touches \(body) across recent entries."
        }
        if labels.count == 1, !lead.isEmpty {
            return "\(lead) shows up repeatedly in recent thoughts."
        }
        if labels.count == 1 {
            return "Several recent memories echo topics around \(labels[0])."
        }
        return "Several recent memories show loosely related themes."
    }

    private static func gistWords(from thoughts: [Thought]) -> [String] {
        var counts: [String: Int] = [:]
        let stopWords: Set<String> = ["the", "and", "this", "that", "have", "with", "your", "from", "been", "will", "just", "when", "what", "need", "were", "into"]
        for thought in thoughts {
            for substring in thought.content.lowercased().split { !$0.isLetter && !$0.isNumber } {
                let word = String(substring)
                guard word.count >= 4, !stopWords.contains(word) else { continue }
                counts[word, default: 0] += 1
            }
        }
        return counts.sorted { $0.value > $1.value }.prefix(4).map(\.key)
    }

    static func fallbackForTheme(_ theme: ReflectionTheme) -> (title: String, summary: String) {
        switch theme {
        case .family:
            return (
                "Family check-ins keep resurfacing",
                "Several recent thoughts mention family reminders or follow-ups."
            )
        case .rest:
            return (
                "Rest and slowing down repeat",
                "A few recent thoughts mention fatigue, rest, or needing more space."
            )
        case .clarity:
            return (
                "Quiet moments bring clarity",
                "Recent entries connect quiet moments or movement with clearer thinking."
            )
        case .work:
            return (
                "Work follow-ups keep appearing",
                "Several entries point to unfinished work items and follow-ups."
            )
        case .startup:
            return (
                "Planning and building keep returning",
                "A few recent thoughts revisit ideas, planning, and next steps."
            )
        case .reminder:
            return (
                "A small reminder",
                "A recent reminder appears connected to a few related memories."
            )
        case .decision:
            return (
                "A decision is still active",
                "A few connected thoughts point to a decision you may still be working through."
            )
        case .unknown:
            return (
                "A gentle pattern is forming",
                "A few recent thoughts appear related and may be worth revisiting."
            )
        }
    }

    static func dynamicTitleFromSignals(
        tags: [String],
        repeatedWords: [String],
        evidenceCount: Int
    ) -> String {
        let merged = tags + repeatedWords
        if has(merged, "family", "mom", "dad", "parents", "home") {
            return evidenceCount >= 3 ? "Family check-ins keep resurfacing" : "Family reminders are resurfacing"
        }
        if has(merged, "work", "career", "job", "meeting", "deadline", "followup", "follow-up") {
            return "Work follow-ups are clustering"
        }
        if has(merged, "rest", "sleep", "tired", "break", "slow", "pause", "recovery") {
            return "Rest and slowing down repeat"
        }
        if has(merged, "health", "recovery", "energy") {
            return "A thread around recovery"
        }
        if has(merged, "walk", "walking", "clarity", "quiet", "focus") {
            return "Quiet moments bring clarity"
        }
        if has(merged, "plan", "planning", "followup", "follow-up", "todo", "next") {
            return "Planning and follow-up keep returning"
        }
        if evidenceCount >= 3 {
            return "Several thoughts point to a thread"
        }
        return "A gentle pattern is forming"
    }

    static func dynamicSummaryFromSignals(
        tags: [String],
        repeatedWords: [String],
        snippets: [String],
        evidenceCount: Int
    ) -> String {
        let merged = tags + repeatedWords
        let topSignals = Array(Set(merged)).prefix(3)
        if !topSignals.isEmpty {
            let label = topSignals.joined(separator: ", ")
            return "Several recent thoughts mention \(label), suggesting a recurring thread."
        }
        if let snippet = snippets.first, !snippet.isEmpty {
            return "Recent entries repeatedly point toward \(snippet)."
        }
        if evidenceCount >= 3 {
            return "Several recent entries point toward a recurring thread."
        }
        return "A few related entries suggest an emerging pattern."
    }
}
