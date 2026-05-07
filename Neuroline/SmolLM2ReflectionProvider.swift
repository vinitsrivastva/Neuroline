import Foundation

final class SmolLM2ReflectionProvider: ReflectionModelProvider {
    let providerName = "smolLM2"
    let promptVersion = "smollm2_reflection_v2"
    var modelVersion: String { generationService.modelIdentifier }

    private let generationService: LocalGenerationService

    init(generationService: LocalGenerationService) {
        self.generationService = generationService
    }

    func isAvailable() -> Bool {
        guard ReflectionGenerationConfig.current.enableSmolLM2Provider else {
            #if DEBUG
            print("[ReflectionModel:SmolLM2] available=false reason=provider_disabled")
            #endif
            return false
        }
        let modelURL = Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension,
            subdirectory: "Models"
        ) ?? Bundle.main.url(
            forResource: LlamaGenerationModelConfig.fileName,
            withExtension: LlamaGenerationModelConfig.fileExtension
        )
        guard let modelURL else {
            #if DEBUG
            print("[ReflectionModel:SmolLM2] available=false reason=model_file_missing")
            #endif
            return false
        }
        let exists = FileManager.default.fileExists(atPath: modelURL.path)
        #if DEBUG
        if !exists {
            print("[ReflectionModel:SmolLM2] available=false reason=model_file_missing")
        }
        #endif
        return exists
    }

    func repairTitle(
        currentTitle: String,
        summary: String,
        dominantTheme: String,
        evidence: ReflectionEvidence
    ) async throws -> String? {
        let prompt = """
        Rewrite only the title.

        Evidence theme: \(dominantTheme)
        Current title: \(currentTitle)
        Summary: \(summary)

        Return only a 2 to 4 word title.
        Do not use Reflection, Today, Memory, Thoughts, Insights, Insight, Pattern, Repeat, or Routine Reflection.
        Examples:
        Rest
        Evening Calm
        Morning Rhythm
        Family Check-In
        Emotional Repair
        Recovery Need
        """
        let raw = try await generationService.generate(prompt: prompt, maxTokens: 24, temperature: 0.15)
        let cleaned = ReflectionInsightValidator.cleanTitle(raw.replacingOccurrences(of: "\"", with: ""))
        guard !cleaned.isEmpty else { return nil }
        return cleaned
    }

    func repairTemporalWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? {
        let prompt = """
        The reflection incorrectly treats old evidence as happening today.
        Rewrite the title, summary, and reflect without saying today, this morning, or this evening unless the evidence was captured today.
        Use "a recent memory", "one note", or "that day" where appropriate.

        Evidence:
        \(numberedEvidenceText(from: evidence.thoughts))

        Current reflection:
        {
          "title": "\(title)",
          "summary": "\(summary)",
          "reflect": "\(reflect)",
          "typeLabel": "\(evidence.insightType.rawValue)"
        }

        Return only valid JSON.
        """
        let raw = try await generationService.generate(prompt: prompt, maxTokens: 180, temperature: 0.1)
        return try parseOutput(raw: raw, fallbackType: evidence.insightType)
    }

    func repairToneWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? {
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
        let raw = try await generationService.generate(prompt: prompt, maxTokens: 200, temperature: 0.12)
        return try parseOutput(raw: raw, fallbackType: evidence.insightType)
    }

    func generateReflection(from evidence: ReflectionEvidence) async throws -> ModelReflectionOutput {
        guard isAvailable() else {
            #if DEBUG
            print("[ReflectionModel:SmolLM2] skipped=true reason=disabled_or_missing")
            #endif
            throw ReflectionProviderError.providerUnavailable("SmolLM2 model file is not available")
        }
        #if DEBUG
        print("[ReflectionModel] provider=smolLM2")
        print("[ReflectionModel:SmolLM2] primaryAttemptStarted=true")
        #endif

        let currentDateString = Self.promptDateFormatter.string(from: Date())
        let primaryPrompt = """
        Return only valid JSON for one private reflection grounded in saved notes.

        Example:
        {
        "title": "Rest",
        "summary": "Rest and tiredness are showing up across a few recent memories.",
        "reflect": "What would help you feel more settled?",
        "typeLabel": "topTheme"
        }

        Tone:
        Write like a calm second brain reflecting back the user's own saved thoughts.
        Use simple, personal language—like a private memory app, not a coach or therapist.
        Do not sound academic, clinical, motivational, or like a productivity coach.
        Do not use phrases like "the evidence suggests", "indicating", "reflects on", "enhances", "supports", "benefits", "cyclical pattern", or "structured routines".
        Prefer phrases like:
        - Your recent notes keep returning to...
        - A few memories seem to circle around...
        - This seems connected to...

        Evidence:
        \(numberedEvidenceText(from: evidence.thoughts))

        Current date:
        \(currentDateString)

        Temporal rule:
        Words like "today", "yesterday", "tonight", "this morning", "this evening", and "now" belong to the original capture time of each thought.
        Do not describe old memories as happening today unless their captured date is the current date.
        When evidence is from the past, use phrases like "a recent thought", "one memory", "that day", or "a previous note" instead of "today".
        Do not create a day timeline unless multiple evidence items from the same actual date support it.

        Return one JSON object.
        The title must be specific to the evidence.
        Do not use Memory, Reflection, Today, Thoughts, Insight, or This Theme as the title.
        Do not write "This is a memory."
        """

        do {
            try await generationService.prepare()
            let raw = try await generationService.generate(
                prompt: primaryPrompt,
                maxTokens: 120,
                temperature: 0.2
            )
            #if DEBUG
            print("[ReflectionModel:SmolLM2] rawOutputPreview=\(ReflectionPipelineDebugLogging.safePreview(raw, maxLength: 120))")
            #endif
            if let output = try parseOutput(raw: raw, fallbackType: evidence.insightType) {
                #if DEBUG
                print("[ReflectionModel:SmolLM2] primaryMalformed=false")
                print("[ReflectionModel:SmolLM2] repairAttemptStarted=false")
                #endif
                return output
            }

            #if DEBUG
            print("[ReflectionModel:SmolLM2] primaryMalformed=true")
            print("[ReflectionModel:SmolLM2] repairAttemptStarted=true")
            #endif

            let repairPrompt = """
            Return only valid JSON for one private reflection from the notes below.

            Example:
            {
            "title": "Evening Calm",
            "summary": "A couple of notes show a shift from feeling low to feeling more relaxed later on.",
            "reflect": "What helped you settle down that day?",
            "typeLabel": "connectedThread"
            }

            Tone: simple personal language—private memory diary, never academic or coach-like.
            Do not say "the evidence suggests", "indicating", "reflects on", "cyclical pattern", "incorporating", or "productivity".

            Evidence:
            \(numberedEvidenceText(from: evidence.thoughts))

            Now return one JSON object for the evidence above.
            Use a specific title.
            Mention the real theme from the evidence.
            Do not use Memory, Reflection, Today, Thoughts, Insight, or This Theme as the title.
            Do not write "This is a memory."
            """
            let repaired = try await generationService.generate(
                prompt: repairPrompt,
                maxTokens: 160,
                temperature: 0.1
            )
            #if DEBUG
            print("[ReflectionModel:SmolLM2] rawOutputPreview=\(ReflectionPipelineDebugLogging.safePreview(repaired, maxLength: 120))")
            #endif
            if let output = try parseOutput(raw: repaired, fallbackType: evidence.insightType) {
                #if DEBUG
                print("[ReflectionModel:SmolLM2] repairMalformed=false")
                #endif
                return output
            }
            #if DEBUG
            print("[ReflectionModel:SmolLM2] repairMalformed=true")
            #endif
            throw ReflectionProviderError.malformedOutput("primary_and_repair_failed")
        } catch let error as ReflectionProviderError {
            throw error
        } catch {
            throw ReflectionProviderError.generationFailed(error.localizedDescription)
        }
    }

    private func parseOutput(
        raw: String,
        fallbackType: MemoryInsightType
    ) throws -> ModelReflectionOutput? {
        guard let extracted = LLMJSONExtractor.extractJSONObject(from: raw),
              let data = extracted.data(using: .utf8) else {
            return nil
        }

        let dto = try decodeDTO(data: data)
        return try dto.toModelOutput(fallbackType: fallbackType)
    }

    private func decodeDTO(data: Data) throws -> ModelReflectionOutputDTO {
        if let decoded = try? JSONDecoder().decode(ModelReflectionOutputDTO.self, from: data) {
            return decoded
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ReflectionProviderError.malformedOutput("json_decode_failed")
        }
        guard
            let title = (root["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
            let summary = (root["summary"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
            let reflect = (root["reflect"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
            let typeLabel = (root["typeLabel"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        else {
            throw ReflectionProviderError.malformedOutput("missing_required_fields")
        }
        return ModelReflectionOutputDTO(title: title, summary: summary, reflect: reflect, typeLabel: typeLabel)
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
