import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

final class AppleFoundationReflectionProvider: ReflectionModelProvider {
    let providerName = "apple-foundation"
    let promptVersion = "apple_reflection_v2"
    let modelVersion = "foundation-models-default"

    func isAppleFoundationAvailable() -> Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return true
        }
        #endif
        return false
    }

    func generateReflection(from evidence: ReflectionEvidence) async throws -> ModelReflectionOutput {
        #if DEBUG
        print("[ReflectionModel] provider=apple-foundation")
        print("[ReflectionModel:Apple] availabilityChecked=true")
        print("[ReflectionProvider] appleAvailable=\(isAppleFoundationAvailable())")
        #endif
        guard isAppleFoundationAvailable() else {
            throw ReflectionProviderError.providerUnavailable("apple_provider_not_implemented")
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = buildPrompt(for: evidence)
            do {
                #if DEBUG
                print("[ReflectionModel:Apple] structuredOutputUsed=false")
                #endif
                let raw = try await generateWithFoundationModel(prompt: prompt)
                #if DEBUG
                print("[ReflectionModel:Apple] rawOutputPreview=\(ReflectionPipelineDebugLogging.safePreview(raw, maxLength: 120))")
                #endif
                #if DEBUG
                print("[ReflectionModel:Apple] outputMode=json-text")
                #endif
                guard let output = try parseOutput(raw: raw, fallbackType: evidence.insightType) else {
                    #if DEBUG
                    print("[ReflectionModel:Apple] generationSucceeded=false")
                    #endif
                    throw ReflectionProviderError.malformedOutput("apple_output_parse_failed")
                }
                #if DEBUG
                print("[ReflectionModel:Apple] generationSucceeded=true")
                #endif
                return output
            } catch let error as ReflectionProviderError {
                #if DEBUG
                print("[ReflectionModel:Apple] generationSucceeded=false")
                #endif
                throw error
            } catch {
                #if DEBUG
                print("[ReflectionModel:Apple] generationSucceeded=false")
                #endif
                throw ReflectionProviderError.generationFailed(error.localizedDescription)
            }
        }
        #endif
        throw ReflectionProviderError.providerUnavailable("apple_provider_not_implemented")
    }

    func repairTitle(
        currentTitle: String,
        summary: String,
        dominantTheme: String,
        evidence: ReflectionEvidence
    ) async throws -> String? {
        guard isAppleFoundationAvailable() else { return nil }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = """
            Rewrite only the title.

            Evidence theme: \(dominantTheme)
            Current title: \(currentTitle)
            Summary: \(summary)

            Return only a 2 to 4 word title.
            Do not use Reflection, Today, Memory, Thoughts, Insights, Insight, Pattern, Repeat, or Routine Reflection.
            """
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            let cleaned = ReflectionInsightValidator.cleanTitle(response.content.replacingOccurrences(of: "\"", with: ""))
            return cleaned.isEmpty ? nil : cleaned
        }
        #endif
        return nil
    }

    func repairTemporalWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? {
        guard isAppleFoundationAvailable() else { return nil }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = """
            The reflection incorrectly treats old evidence as happening today.
            Rewrite the title, summary, and reflect without saying today, this morning, or this evening unless the evidence was captured today.
            Use "a recent memory", "one note", or "that day" where appropriate.
            Return only valid JSON.

            Evidence:
            \(numberedEvidenceText(from: evidence.thoughts))

            Current reflection:
            {
              "title": "\(title)",
              "summary": "\(summary)",
              "reflect": "\(reflect)",
              "typeLabel": "\(evidence.insightType.rawValue)"
            }
            """
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            return try parseOutput(raw: response.content, fallbackType: evidence.insightType)
        }
        #endif
        return nil
    }

    func repairToneWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? {
        guard isAppleFoundationAvailable() else { return nil }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let evidenceText = numberedEvidenceText(from: evidence.thoughts)
            let prompt = """
            The previous reflection sounded too generic or academic.

            Rewrite it to sound like a private memory reflection.
            Use simple, personal language.
            Do not use phrases like "the evidence suggests", "indicating", "reflects on", "cyclical pattern", "daily obligations", or "incorporate more".
            Use only the saved thoughts.

            Evidence:
            \(evidenceText)

            Current title:
            \(title)

            Current summary:
            \(summary)

            Current reflect:
            \(reflect)

            Return only valid JSON:
            {
              "title": "",
              "summary": "",
              "reflect": "",
              "typeLabel": ""
            }
            """
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            return try parseOutput(raw: response.content, fallbackType: evidence.insightType)
        }
        #endif
        return nil
    }

    private func buildPrompt(for evidence: ReflectionEvidence) -> String {
        let dominantTheme = evidence.dominantTheme ?? "unknown"
        let evidenceText = numberedEvidenceText(from: evidence.thoughts)

        return """
        You are Neuroline, a private memory reflection engine.

        Your job:
        Reflect back a small pattern from the user's saved thoughts.
        Make it feel personal, calm, and memory-like.

        Dominant theme:
        \(dominantTheme)

        Saved thoughts:
        \(evidenceText)

        Voice rules:
        Write in second person.
        Say "your recent notes" or "you keep returning to".
        Never say "the user", "the person", "the individual", or "they".
        Do not sound academic, clinical, therapeutic, motivational, or like a coach.
        Do not use phrases like "the evidence suggests", "indicating", "reflects on", "demonstrates", "overall well-being", "current mindset", or "fulfilling or challenging".

        Meaning rules:
        Use only what is present in the saved thoughts.
        Do not invent emotions, medical benefits, productivity benefits, or conclusions.
        Do not over-explain.
        Do not create advice.
        Do not summarize like a report.
        Capture the human pattern behind the thoughts.

        Title rules:
        The title must be 2 to 4 words.
        The title must feel natural and specific.
        Do not start with "On", "Thoughts On", "Reflection On", or "Reflecting On".
        Do not use generic titles like Memory, Reflection, Thoughts, Today, Insight, Pattern, or This Theme.

        Good title examples:
        Upcoming Plans
        Driving Plans
        Morning Rhythm
        Evening Calm
        Rest
        Family Check-In
        Emotional Repair
        Something Unfinished

        Summary rules:
        Write one short sentence.
        Make it sound like a private memory reflection.
        Good summary style:
        "Your recent notes keep circling around visits, driving, and decisions about what to do next."
        "A few memories seem connected by rest, tiredness, and trying to slow down."
        "You keep returning to plans that still feel a little unresolved."

        Reflect question rules:
        Write one short question.
        The question should feel like a quiet nudge, not therapy or coaching.
        Good question style:
        "What would make this feel clearer?"
        "What feels worth following through on?"
        "What part of this still feels unresolved?"
        "What would make the next step easier?"
        "What keeps pulling your attention back here?"

        Return only valid JSON:
        {
          "title": "",
          "summary": "",
          "reflect": "",
          "typeLabel": ""
        }

        typeLabel must be one of:
        topTheme, connectedThread, unfinishedLoop, recurringPattern, gentleReminder
        """
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    private func generateWithFoundationModel(prompt: String) async throws -> String {
        let session = LanguageModelSession()
        let response = try await session.respond(to: prompt)
        return response.content
    }
    #endif

    private func parseOutput(raw: String, fallbackType: MemoryInsightType) throws -> ModelReflectionOutput? {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw),
              let data = extracted.data(using: .utf8) else {
            return nil
        }
        let dto: ModelReflectionOutputDTO
        if let decoded = try? JSONDecoder().decode(ModelReflectionOutputDTO.self, from: data) {
            dto = decoded
        } else if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let title = root["title"] as? String,
                  let summary = root["summary"] as? String,
                  let reflect = root["reflect"] as? String,
                  let typeLabel = root["typeLabel"] as? String {
            dto = ModelReflectionOutputDTO(title: title, summary: summary, reflect: reflect, typeLabel: typeLabel)
        } else {
            throw ReflectionProviderError.malformedOutput("apple_json_decode_failed")
        }

        return try dto.toModelOutput(fallbackType: fallbackType)
    }

    private func numberedEvidenceText(from thoughts: [Thought]) -> String {
        thoughts.prefix(5).enumerated().map { i, t in
            let now = Date()
            let cal = Calendar.current
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: t.createdAt), to: cal.startOfDay(for: now)).day ?? 0
            let captureLine = days >= 0
                ? "Captured \(days) day\(days == 1 ? "" : "s") ago:"
                : "Captured on \(Self.evidenceDateFormatter.string(from: t.createdAt)):"
            let content = t.content.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(i + 1). \(captureLine)\n\"\(content)\""
        }.joined(separator: "\n")
    }

    private static let evidenceDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy 'at' h:mm a"
        return f
    }()

    private static let promptDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy"
        return f
    }()
}
