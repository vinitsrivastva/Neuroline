import Foundation

/// Parsed model JSON for reflection — used only when validating Llama output (not persisted as-is).
struct ParsedReflection: Equatable {
    let title: String
    let summary: String
    /// Gentle self-reflection prompt / question (JSON key `reflect` or equivalent).
    let reflect: String
    let typeLabel: String?
}

struct ReflectionValidationResult {
    let accepted: Bool
    let reason: String?
    let weakTitle: Bool
    let weakSummary: Bool
    let weakPrompt: Bool
    let academicToneSummary: Bool
    let academicToneReflect: Bool
    let quizPromptDetected: Bool
    let promptTemplateEchoDetected: Bool
    let meaningfulOverlap: Bool
    let themeGroundingPassed: Bool
}

struct EvidencePurityResult {
    let dominantTheme: String
    let dominantThemeCount: Int
    let totalEvidenceCount: Int
    let purityScore: Double
    let offThemeThoughtIDs: [String]
}

enum ReflectionModelOutputQuality {
    /// Display + validation title: split embedded camelCase, strip noisy meta-words, title-case words.
    static func normalizeReflectionTitle(_ title: String) -> String {
        var cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)

        var prev = ""
        while cleaned != prev {
            prev = cleaned
            cleaned = cleaned.replacingOccurrences(
                of: "([a-z])([A-Z])",
                with: "$1 $2",
                options: .regularExpression
            )
        }

        let removableWords = [
            "Insights", "Insight", "Reflection", "Reflections", "Repeat", "Pattern"
        ]
        let removableLower = Set(removableWords.map { $0.lowercased() })
        let segments = cleaned
            .split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            .map(String.init)
        let filtered = segments.filter { !removableLower.contains($0.lowercased()) }
        cleaned = filtered.joined(separator: " ")

        cleaned = cleaned.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.isEmpty {
            return "Something Worth Noticing"
        }

        return titleCaseWords(cleaned)
    }

    private static func titleCaseWords(_ s: String) -> String {
        s.split(separator: " ")
            .map { word in
                guard let first = word.first else { return "" }
                return String(first).uppercased() + String(word.dropFirst()).lowercased()
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func normalizePlanningTitle(_ title: String, dominantTheme: String) -> String {
        let lower = title.lowercased()
        if dominantTheme == "driving" || lower.contains("driv") || lower.contains("car") {
            return "Driving Plans"
        }
        if dominantTheme == "birthday" || lower.contains("birthday") {
            return "Birthday Plans"
        }
        if dominantTheme == "socialPlans" || lower.contains("friend") || lower.contains("visit") || lower.contains("discuss") {
            return "Social Visit"
        }
        if dominantTheme == "planning" || lower.contains("plan") || lower.contains("tomorrow") || lower.contains("next week") {
            return "Upcoming Plans"
        }
        return title
    }

    static func displayLabel(forTheme theme: String) -> String {
        switch theme {
        case "planning": return "Planning"
        case "driving": return "Driving Plans"
        case "birthday": return "Birthday Plans"
        case "socialPlans": return "Social Plans"
        default: return theme
        }
    }

    /// Substrings that read as academic, coach-y, or generic wellness copy.
    /// Kept coarse enough to reject obvious template-speak without matching normal words
    /// (e.g. bare "productivity", "indicating") that would drop most honest model cards.
    private static let bannedAcademicPhrases: [String] = [
        "the evidence suggests",
        "reflects on",
        "cyclical pattern",
        "structured routines",
        "overall well-being",
        "incorporate more",
        "daily obligations",
        "recurring thread"
    ]

    static func containsBannedAcademicPhrases(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedAcademicPhrases.contains { lower.contains($0) }
    }

    /// Title still looks like a placeholder after `normalizeReflectionTitle`.
    static func hasWeakGeneratedTitleTokens(_ normalizedTitle: String) -> Bool {
        let lower = normalizedTitle.lowercased()
        if lower.contains("this theme") { return true }

        /// Meta-ish tokens models use for titles; omit memory/thought/memories — those are legitimate in real titles.
        let bannedTokens: Set<String> = [
            "insights", "insight", "reflection", "reflections", "repeat"
        ]
        let tokens = lower.split(separator: " ").map(String.init)
        if tokens.contains(where: { bannedTokens.contains($0) }) {
            return true
        }
        return false
    }

    static func relativeTimeTerms(in text: String) -> [String] {
        let lower = text.lowercased()
        let terms = ["today", "yesterday", "tonight", "this morning", "this evening", "now", "by evening", "throughout today", "your day started"]
        return terms.filter { lower.contains($0) }
    }

    static func violatesTemporalGrounding(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence,
        currentDate: Date
    ) -> Bool {
        let combined = "\(title) \(summary) \(reflect)".lowercased()
        let terms = relativeTimeTerms(in: combined)
        guard !terms.isEmpty else { return false }
        let cal = Calendar.current
        let capturedToday = evidence.thoughts.filter { cal.isDate($0.createdAt, inSameDayAs: currentDate) }.count
        return capturedToday == 0
    }
    enum ReflectionParseSource: Equatable {
        case primary
        case repair
    }

    /// Metadata strings that must never be promoted to `title` when the model omits a real title.
    private static let typeLabelAsTitleBlocklist: Set<String> = [
        "memory", "toptheme", "top theme", "gentlereminder", "gentle reminder",
        "connectedthread", "connected thread", "unfinishedloop", "unfinished loop",
        "recurringpattern", "recurring pattern", "gentlesignal", "gentle signal"
    ]

    static func titleLooksLikeTypeLabelMetadata(_ title: String) -> Bool {
        let n = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
        if typeLabelAsTitleBlocklist.contains(title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            return true
        }
        return typeLabelAsTitleBlocklist.contains(n)
    }

    static func isWeakReflectionTitle(_ title: String) -> Bool {
        let normalized = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let weakTitles: Set<String> = [
            "memory",
            "memories",
            "reflection",
            "thought",
            "thoughts",
            "today",
            "this theme",
            "this memory",
            "recent memory",
            "recent thoughts",
            "general",
            "note",
            "insight"
        ]

        if weakTitles.contains(normalized) {
            return true
        }

        if normalized.count < 4 {
            return true
        }

        return false
    }

    static func isWeakOrPaddedTitle(_ title: String) -> Bool {
        let lower = title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if lower.contains("reflection") { return true }
        if lower.contains("reflects on") { return true }
        if lower.contains("the evidence suggests") { return true }
        if lower.hasPrefix("reflecting on ") { return true }
        if lower.hasPrefix("reflection on ") { return true }
        if lower.hasPrefix("on ") { return true }
        if lower.contains("personal reflection") { return true }
        if lower.contains("and personal") { return true }
        if lower.hasSuffix(" and") { return true }
        if lower.hasSuffix(" and personal") { return true }
        if lower.hasSuffix(" on") { return true }
        if lower == "today" { return true }
        if lower.contains("pattern is forming") { return true }
        if lower.contains("routine reflection") { return true }
        if lower == "relaxation today" { return true }
        if lower == "memory" || lower == "thoughts" || lower == "thought" { return true }
        if title.split(separator: " ").count > 5 { return true }
        return false
    }

    static func isWeakReflectionSummary(_ summary: String) -> Bool {
        let lower = summary
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let weakSummaries = [
            "this is a memory",
            "this is a reflection",
            "i found a few related memories around this",
            "there are some related memories",
            "this memory is about",
            "this reflection is about",
            "you have some thoughts",
            "your thoughts are connected",
            "a few memories are connected"
        ]

        if weakSummaries.contains(where: { lower.contains($0) }) {
            return true
        }

        if lower.count < 45 {
            return true
        }

        return false
    }

    static func isWeakReflectionPrompt(_ prompt: String) -> Bool {
        let lower = prompt
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let weakPrompts = [
            "think about this",
            "reflect on this",
            "what do you think",
            "what is this about",
            "how does this make you feel",
            "what is the memory"
        ]

        if weakPrompts.contains(where: { lower.contains($0) }) {
            return true
        }

        if lower.count < 25 {
            return true
        }

        return false
    }

    static func isQuizLikePrompt(_ prompt: String) -> Bool {
        let lower = prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let quizLike = [
            "what is the name of",
            "who was",
            "which person",
            "what did the person",
            "what was the name"
        ]
        return quizLike.contains { lower.contains($0) }
    }

    static func containsPromptTemplateEcho(title: String, summary: String, reflect: String) -> Bool {
        let combined = "\(title) \(summary) \(reflect)".lowercased()
        let markers = [
            "short specific theme",
            "2 to 5 words",
            "one specific sentence",
            "one gentle self-reflection question",
            "grounded in the evidence",
            "required json",
            "return only valid json"
        ]
        return markers.contains { combined.contains($0) }
    }

    static func extractMeaningfulKeywords(from text: String) -> Set<String> {
        let genericSkip: Set<String> = [
            "the", "and", "a", "an", "to", "of", "in", "on", "for", "is", "are", "was", "were",
            "it", "this", "that", "you", "your", "my", "me", "with", "as", "at", "be", "have",
            "has", "had", "but", "or", "so", "if", "not", "from", "by", "about", "into", "than",
            "then", "there", "here", "just", "very", "also", "some", "any", "can", "will", "would",
            "could", "should", "when", "what", "who", "how", "why", "which", "where", "too", "more",
            "most", "much", "such", "these", "those", "they", "them", "their", "we", "our", "been",
            "memory", "memories", "thought", "thoughts", "reflect", "reflection", "today", "recent",
            "pattern", "patterns", "insight", "note", "theme", "themes", "gentle", "signal"
        ]

        let cleaned = text.lowercased().replacingOccurrences(
            of: "[^a-z0-9\\s]",
            with: " ",
            options: .regularExpression
        )
        let parts = cleaned.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        var out = Set<String>()
        for w in parts {
            let t = w.lowercased()
            guard t.count >= 2 else { continue }
            if genericSkip.contains(t) { continue }
            out.insert(t)
        }
        return out
    }

    static func hasEvidenceOverlap(
        title: String,
        summary: String,
        prompt: String,
        evidenceTexts: [String]
    ) -> Bool {
        let generated = "\(title) \(summary) \(prompt)"
        let generatedKeywords = extractMeaningfulKeywords(from: generated)
        let evidenceKeywords = extractMeaningfulKeywords(from: evidenceTexts.joined(separator: " "))

        let overlap = generatedKeywords.intersection(evidenceKeywords)

        return overlap.count >= 1
    }

    static func hasMeaningfulEvidenceGrounding(
        title: String,
        summary: String,
        reflect: String,
        evidenceTexts: [String]
    ) -> Bool {
        hasEvidenceOverlap(title: title, summary: summary, prompt: reflect, evidenceTexts: evidenceTexts)
    }

    static func detectThoughtThemes(_ text: String) -> Set<String> {
        let t = text.lowercased()
        var out = Set<String>()
        if containsAny(t, ["relaxed", "rest", "tired", "sleep", "low", "energy", "recovery", "calm"]) { out.insert("rest") }
        if containsAny(t, ["mom", "dad", "family", "fight", "wife", "daughter", "call", "check-in"]) { out.insert("family") }
        if containsAny(t, ["morning", "6am", "wake", "alarm", "breakfast", "walk"]) { out.insert("morningRhythm") }
        if containsAny(t, ["sorry", "embarrassed", "regret", "guilt", "repair"]) { out.insert("emotionalRepair") }
        if containsAny(t, ["avocado", "protein", "lunch", "breakfast", "walk", "health"]) { out.insert("healthRoutine") }
        if containsAny(t, ["fragrance", "scent", "hilton", "sheraton", "ga223010", "velra", "diffuser", "test first"]) {
            out.insert("fragranceTesting")
        }
        if containsAny(t, ["plan", "planning", "next week", "tomorrow", "should i do", "discussing", "visit", "visiting"]) {
            out.insert("planning")
        }
        if containsAny(t, ["drive", "driving", "car", "hours", "long drive"]) {
            out.insert("driving")
        }
        if containsAny(t, ["birthday", "birthday plan", "what should i do for my birthday"]) {
            out.insert("birthday")
        }
        if containsAny(t, ["friend", "friends", "visiting", "rayeef", "discussed"]) {
            out.insert("socialPlans")
        }
        // fragranceTesting should not imply productClarity unless explicit product/app mention.
        if containsAny(t, ["app", "product", "design", "recall", "reflection", "neuroline", "workline"]) {
            out.insert("productClarity")
        }
        return out
    }

    static func computeEvidencePurity(_ thoughts: [Thought]) -> EvidencePurityResult {
        guard !thoughts.isEmpty else {
            return EvidencePurityResult(dominantTheme: "unknown", dominantThemeCount: 0, totalEvidenceCount: 0, purityScore: 0, offThemeThoughtIDs: [])
        }
        var themeCounts: [String: Int] = [:]
        var thoughtThemes: [String: Set<String>] = [:]
        for t in thoughts {
            let th = detectThoughtThemes(t.content)
            thoughtThemes[t.id] = th
            if th.isEmpty {
                themeCounts["unknown", default: 0] += 1
            } else {
                for s in th { themeCounts[s, default: 0] += 1 }
            }
        }
        var dominant = themeCounts.max(by: { $0.value < $1.value })?.key ?? "unknown"
        if dominant == "unknown" {
            let joined = thoughts.map(\.content).joined(separator: " ").lowercased()
            if containsAny(joined, ["drive", "driving", "car", "long drive"]) { dominant = "driving" }
            else if containsAny(joined, ["birthday", "birthday plan", "what should i do for my birthday"]) { dominant = "birthday" }
            else if containsAny(joined, ["friend", "friends", "visiting", "rayeef", "discussed"]) { dominant = "socialPlans" }
            else if containsAny(joined, ["plan", "planning", "tomorrow", "next week", "visit", "visiting"]) { dominant = "planning" }
        }
        let dominantCount = themeCounts[dominant] ?? 0
        let total = thoughts.count
        let purity = total == 0 ? 0 : Double(dominantCount) / Double(total)
        let off = thoughts.compactMap { t -> String? in
            let th = thoughtThemes[t.id] ?? []
            return th.contains(dominant) || (dominant == "unknown" && th.isEmpty) ? nil : t.id
        }
        return EvidencePurityResult(
            dominantTheme: dominant,
            dominantThemeCount: dominantCount,
            totalEvidenceCount: total,
            purityScore: purity,
            offThemeThoughtIDs: off
        )
    }

    static func filterEvidenceToDominantTheme(_ thoughts: [Thought], dominantTheme: String) -> [Thought] {
        let filtered = thoughts.filter { detectThoughtThemes($0.content).contains(dominantTheme) }
        if filtered.count >= 2 { return filtered }
        return thoughts
    }

    static func detectedThemes(in evidenceTexts: [String]) -> [String] {
        let joined = evidenceTexts.joined(separator: " ").lowercased()
        var out: [String] = []
        if containsAny(joined, ["relaxed", "rest", "tired", "sleep", "recovery"]) { out.append("rest") }
        if containsAny(joined, ["mom", "family", "fight", "daughter", "wife"]) { out.append("family") }
        if containsAny(joined, ["sorry", "embarrassed", "regret", "guilt"]) { out.append("emotional_repair") }
        if containsAny(joined, ["walk", "breakfast", "morning", "6am", "alarm"]) { out.append("morning_rhythm") }
        if containsAny(joined, ["go out", "going out"]) { out.append("going_out") }
        if containsAny(joined, ["app", "product", "design", "recall", "reflection", "neuroline", "workline"]) { out.append("product_clarity") }
        if containsAny(joined, ["fragrance", "scent", "hilton", "sheraton", "ga223010", "velra", "diffuser"]) { out.append("fragrance_testing") }
        if containsAny(joined, ["plan", "planning", "next week", "tomorrow", "should i do", "discussing", "visit", "visiting"]) { out.append("planning") }
        if containsAny(joined, ["drive", "driving", "car", "hours", "long drive"]) { out.append("driving") }
        if containsAny(joined, ["birthday", "birthday plan", "what should i do for my birthday"]) { out.append("birthday") }
        if containsAny(joined, ["friend", "friends", "visiting", "rayeef", "discussed"]) { out.append("social_plans") }
        return out
    }

    static func hasThemeGrounding(
        title: String,
        summary: String,
        reflect: String,
        evidenceTexts: [String]
    ) -> Bool {
        let evidenceThemes = Set(detectedThemes(in: evidenceTexts))
        guard !evidenceThemes.isEmpty else { return false }
        let generated = "\(title) \(summary) \(reflect)".lowercased()
        if evidenceThemes.contains("rest"), containsAny(generated, ["rest", "sleep", "tired", "recovery"]) { return true }
        if evidenceThemes.contains("family"), containsAny(generated, ["family", "mom", "home", "repair"]) { return true }
        if evidenceThemes.contains("emotional_repair"), containsAny(generated, ["sorry", "embarrassed", "repair", "regret"]) { return true }
        if evidenceThemes.contains("morning_rhythm"), containsAny(generated, ["morning", "walk", "breakfast", "rhythm"]) { return true }
        if evidenceThemes.contains("going_out"), containsAny(generated, ["going out", "outside", "social"]) { return true }
        if evidenceThemes.contains("product_clarity"), containsAny(generated, ["product", "design", "recall", "app"]) { return true }
        if evidenceThemes.contains("planning"), containsAny(generated, ["plan", "planning", "upcoming", "tomorrow", "next week"]) { return true }
        if evidenceThemes.contains("driving"), containsAny(generated, ["drive", "driving", "car", "road", "hours"]) { return true }
        if evidenceThemes.contains("birthday"), containsAny(generated, ["birthday", "celebrate", "plans"]) { return true }
        if evidenceThemes.contains("social_plans"), containsAny(generated, ["friend", "friends", "visit", "visiting", "social"]) { return true }
        return false
    }

    static func validateModelReflection(
        parsed: ParsedReflection,
        evidenceTexts: [String]
    ) -> ReflectionValidationResult {
        let rawTitle = parsed.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = normalizeReflectionTitle(parsed.title)
        /// Use both raw model title + normalized phrase for overlap/theme checks so normalization doesn’t erase grounding keywords.
        let groundingTitleProbe = rawTitle.isEmpty ? displayTitle : "\(rawTitle) \(displayTitle)"
        let weakTitle = isWeakReflectionTitle(displayTitle)
            || isWeakOrPaddedTitle(displayTitle)
            || titleLooksLikeTypeLabelMetadata(displayTitle)
            || hasWeakGeneratedTitleTokens(displayTitle)
        let weakSummary = isWeakReflectionSummary(parsed.summary)
        let weakPrompt = isWeakReflectionPrompt(parsed.reflect)
        let academicSummary = containsBannedAcademicPhrases(parsed.summary)
        let academicReflect = containsBannedAcademicPhrases(parsed.reflect)
        let quiz = isQuizLikePrompt(parsed.reflect)
        let promptEcho = containsPromptTemplateEcho(title: displayTitle, summary: parsed.summary, reflect: parsed.reflect)
        let meaningful = hasMeaningfulEvidenceGrounding(
            title: groundingTitleProbe,
            summary: parsed.summary,
            reflect: parsed.reflect,
            evidenceTexts: evidenceTexts
        )
        let theme = hasThemeGrounding(
            title: groundingTitleProbe,
            summary: parsed.summary,
            reflect: parsed.reflect,
            evidenceTexts: evidenceTexts
        )

        let accepted = !weakTitle && !weakSummary && !weakPrompt && !academicSummary && !academicReflect
            && !quiz && !promptEcho && (meaningful || theme)
        let reason: String?
        if promptEcho { reason = "prompt_template_echo" }
        else if academicSummary { reason = "academic_tone_summary" }
        else if academicReflect { reason = "academic_tone_reflect" }
        else if weakTitle { reason = "weak_generic_title" }
        else if weakSummary { reason = "weak_generic_summary" }
        else if weakPrompt { reason = "weak_generic_prompt" }
        else if quiz { reason = "quiz_prompt" }
        else if !(meaningful || theme) { reason = "grounding_failed" }
        else { reason = nil }

        return ReflectionValidationResult(
            accepted: accepted,
            reason: reason,
            weakTitle: weakTitle,
            weakSummary: weakSummary,
            weakPrompt: weakPrompt,
            academicToneSummary: academicSummary,
            academicToneReflect: academicReflect,
            quizPromptDetected: quiz,
            promptTemplateEchoDetected: promptEcho,
            meaningfulOverlap: meaningful,
            themeGroundingPassed: theme
        )
    }

    private static func containsAny(_ text: String, _ terms: [String]) -> Bool {
        terms.contains(where: { text.contains($0) })
    }

    /// Content-quality gate: generic/short text and evidence overlap (excludes semantic grounding checks).
    static func isHighQualityModelReflection(
        parsed: ParsedReflection,
        evidenceTexts: [String]
    ) -> Bool {
        let wt = isWeakReflectionTitle(parsed.title) || titleLooksLikeTypeLabelMetadata(parsed.title)
        let ws = isWeakReflectionSummary(parsed.summary)
        let wp = isWeakReflectionPrompt(parsed.reflect)
        let overlap = hasEvidenceOverlap(
            title: parsed.title,
            summary: parsed.summary,
            prompt: parsed.reflect,
            evidenceTexts: evidenceTexts
        )
        return !wt && !ws && !wp && overlap
    }

    struct QualityAssessment: Equatable {
        let accepted: Bool
        /// Primary failure label for logs, e.g. `weak_generic_title` or umbrella `weak_model_output`.
        let rejectionReason: String?
        /// Same as rejection when quality fails; includes `weak_generic_*` for diagnostics.
        let specificFailureReason: String?
        let weakTitle: Bool
        let weakSummary: Bool
        let weakPrompt: Bool
        /// True when at least one meaningful keyword overlaps evidence (quality pass for overlap).
        let evidenceKeywordOverlap: Bool
    }

    /// Structured content-quality result for debug logging (same rules as `isHighQualityModelReflection`).
    static func assessContentQuality(
        parsed: ParsedReflection,
        evidenceTexts: [String]
    ) -> QualityAssessment {
        let wt = isWeakReflectionTitle(parsed.title) || titleLooksLikeTypeLabelMetadata(parsed.title)
        let ws = isWeakReflectionSummary(parsed.summary)
        let wp = isWeakReflectionPrompt(parsed.reflect)
        let overlap = hasEvidenceOverlap(
            title: parsed.title,
            summary: parsed.summary,
            prompt: parsed.reflect,
            evidenceTexts: evidenceTexts
        )

        let specificReason: String?
        if wt { specificReason = "weak_generic_title" }
        else if ws { specificReason = "weak_generic_summary" }
        else if wp { specificReason = "weak_generic_prompt" }
        else if !overlap { specificReason = "no_evidence_overlap" }
        else { specificReason = nil }

        let ok = specificReason == nil

        return QualityAssessment(
            accepted: ok,
            rejectionReason: ok ? nil : "weak_model_output",
            specificFailureReason: specificReason,
            weakTitle: wt,
            weakSummary: ws,
            weakPrompt: wp,
            evidenceKeywordOverlap: overlap
        )
    }

    static func logQualityRejection(
        parseSource: ReflectionParseSource,
        assessment: QualityAssessment,
        titleLine: String,
        summaryLine: String,
        groundingRejected: Bool
    ) {
        #if DEBUG
        print("[ReflectionModel] modelOutputMalformed=true")
        if parseSource == .repair {
            print("[ReflectionModel] repairJsonParseSuccess=true")
        }
        if groundingRejected {
            print("[Reflection] rejectionReason=grounding_rejected")
            print("[Reflection] reflectionCardAccepted=false")
            return
        }
        print("[ReflectionQuality] weakTitle=\(assessment.weakTitle) title=\(titleLine)")
        print("[ReflectionQuality] weakSummary=\(assessment.weakSummary) summary=\(summaryLine)")
        print("[ReflectionQuality] weakPrompt=\(assessment.weakPrompt)")
        print("[ReflectionQuality] evidenceOverlap=\(assessment.evidenceKeywordOverlap)")
        if let s = assessment.specificFailureReason {
            print("[Reflection] rejectionReason=\(s)")
        }
        print("[Reflection] rejectionReason=\(assessment.rejectionReason ?? "weak_model_output")")
        print("[Reflection] reflectionCardAccepted=false")
        #endif
    }
}
