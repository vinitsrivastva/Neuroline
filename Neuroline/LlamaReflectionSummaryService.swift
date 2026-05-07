import Foundation

/// Provider-routed reflection summary service. Keeps `ReflectionSummaryService` contract used by the engine.
final class LlamaReflectionSummaryService: ReflectionSummaryService {
    private let appleProvider: ReflectionModelProvider
    private let generationService: LocalGenerationService
    private let fallback: ReflectionSummaryService
    private let config: ReflectionGenerationConfig

    init(
        generationService: LocalGenerationService,
        config: ReflectionGenerationConfig = .current,
        fallback: ReflectionSummaryService = RuleBasedReflectionSummaryService()
    ) {
        self.generationService = generationService
        self.appleProvider = AppleFoundationReflectionProvider()
        self.fallback = fallback
        self.config = config
    }

    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought],
        refreshMode: ReflectionRefreshMode
    ) async throws -> MemoryInsightDraft {
        let provider: ReflectionModelProvider
        do {
            provider = try selectedProvider()
        } catch let e as ReflectionProviderError {
            #if DEBUG
            print("[ReflectionModel] completedWithModel=false")
            print("[ReflectionModel] validationPassed=false")
            print("[ReflectionModel] rejectionReason=\(e)")
            #endif
            throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughts.map(\.id))
        } catch {
            throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughts.map(\.id))
        }
        #if DEBUG
        print("[ReflectionProvider] selected=\(provider.providerName)")
        print("[ReflectionProvider] actualBackend=\(provider.providerName)")
        print("[ReflectionFallback] completedFallbackEnabled=\(ReflectionGenerationPolicy.enableReflectionFallbackCards)")
        print("[ReflectionFallback] completedFallbackCardCreated=false")
        #endif

        var filteredThoughts = evidenceThoughts
        let purity = ReflectionModelOutputQuality.computeEvidencePurity(evidenceThoughts)
        if purity.purityScore < 0.70 {
            filteredThoughts = ReflectionModelOutputQuality.filterEvidenceToDominantTheme(
                evidenceThoughts,
                dominantTheme: purity.dominantTheme
            )
        }
        let removedIds = Set(evidenceThoughts.map(\.id)).subtracting(Set(filteredThoughts.map(\.id)))

        let evidence = ReflectionEvidence(
            insightType: type,
            draftTitle: draftTitle,
            draftSummary: draftSummary,
            thoughts: filteredThoughts,
            dominantTheme: purity.dominantTheme
        )
        let themeForDisplay = ReflectionModelOutputQuality.displayLabel(forTheme: purity.dominantTheme)
        let timeWindow = "30d"
        let cacheKey = ReflectionCacheKeyFactory.makeReflectionCacheKey(
            providerName: provider.providerName,
            promptVersion: provider.promptVersion,
            modelVersion: provider.modelVersion,
            timeWindow: timeWindow,
            insightType: type,
            evidence: evidence
        )
        #if DEBUG
        let selectedEvidenceIDs = evidence.thoughts.map(\.id)
        let selectedEvidencePreview = evidence.thoughts.prefix(3).map { ReflectionPipelineDebugLogging.safePreview($0.content, maxLength: 70) }.joined(separator: " | ")
        let detectedThemes = ReflectionModelOutputQuality.detectedThemes(in: evidence.thoughts.map(\.content)).joined(separator: ",")
        let now = Date()
        let capturedTodayCount = evidence.thoughts.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: now) }.count
        let sortedDates = evidence.thoughts.map(\.createdAt).sorted()
        let range = sortedDates.isEmpty ? "none" : "\(Self.debugDateFormatter.string(from: sortedDates.first!)) ... \(Self.debugDateFormatter.string(from: sortedDates.last!))"
        print("[ReflectionEvidence] insightType=\(type.rawValue)")
        print("[ReflectionEvidence] selectedEvidenceCount=\(selectedEvidenceIDs.count)")
        print("[ReflectionEvidence] selectedEvidenceIDs=\(selectedEvidenceIDs.joined(separator: ","))")
        print("[ReflectionEvidence] selectedEvidencePreview=\(selectedEvidencePreview)")
        print("[ReflectionEvidence] detectedThemes=\(detectedThemes)")
        print("[ReflectionEvidence] evidenceDateRange=\(range)")
        print("[ReflectionEvidence] evidenceCapturedTodayCount=\(capturedTodayCount)")
        print("[ReflectionTemporal] currentDate=\(Self.debugDateFormatter.string(from: now))")
        print("[ReflectionEvidence] purityScore=\(String(format: "%.2f", purity.purityScore))")
        print("[ReflectionEvidence] dominantTheme=\(purity.dominantTheme)")
        print("[ReflectionEvidence] dominantThemeLabel=\(themeForDisplay)")
        print("[ReflectionEvidence] offThemeRemovedCount=\(removedIds.count)")
        print("[ReflectionEvidence] offThemeRemovedIDs=\(Array(removedIds).joined(separator: ","))")
        print("[ReflectionCache] lookupKey=\(cacheKey)")
        #endif
        if refreshMode != .forceRegenerate, let cached = ReflectionCardCacheStore.shared.card(for: cacheKey) {
            #if DEBUG
            print("[ReflectionCache] hit=true")
            print("[ReflectionCache] reused=true")
            print("[ReflectionCache] reusedCardTitle=\(cached.card.title)")
            print("[ReflectionModel] skipped=true reason=cache_hit")
            print("[ReflectionModel] called=false")
            #endif
            return MemoryInsightDraft(
                title: ReflectionModelOutputQuality.normalizeReflectionTitle(cached.card.title),
                summary: "\(cached.card.summary)\n\n\(cached.card.reflect)",
                engine: provider.providerName == "apple-foundation" ? .appleFoundation : .llamaLocal,
                cacheKey: cacheKey
            )
        }
        #if DEBUG
        print("[ReflectionCache] hit=false")
        print("[ReflectionCache] reused=false")
        print("[ReflectionModel] skipped=false reason=cache_miss")
        print("[ReflectionModel] called=true")
        #endif
        if refreshMode != .forceRegenerate, ReflectionCardCacheStore.shared.hasFailedAttempt(cacheKey: cacheKey) {
            #if DEBUG
            print("[ReflectionPending] cachedFailedAttempt=true")
            print("[ReflectionPending] sameEvidenceRetryBlocked=true")
            #endif
            throw ReflectionProviderError.validationFailed("same_evidence_pending_cached")
        }
        do {
            var output = try await provider.generateReflection(from: evidence)
            output = Self.withNormalizedTitles(output, dominantTheme: evidence.dominantTheme)
            var temporalViolation = ReflectionModelOutputQuality.violatesTemporalGrounding(
                title: output.title,
                summary: output.summary,
                reflect: output.reflect,
                evidence: evidence,
                currentDate: Date()
            )
            let relativeTerms = ReflectionModelOutputQuality.relativeTimeTerms(in: "\(output.title) \(output.summary) \(output.reflect)")
            #if DEBUG
            print("[ReflectionTemporal] relativeTimeTermsDetected=\(relativeTerms.joined(separator: ","))")
            print("[ReflectionTemporal] temporalGroundingViolation=\(temporalViolation)")
            #endif
            if temporalViolation {
                #if DEBUG
                print("[ReflectionTemporal] temporalRepairAttempted=true")
                #endif
                if let temporalRepaired = try await provider.repairTemporalWording(
                    title: output.title,
                    summary: output.summary,
                    reflect: output.reflect,
                    evidence: evidence
                ) {
                    output = temporalRepaired
                    temporalViolation = ReflectionModelOutputQuality.violatesTemporalGrounding(
                        title: output.title,
                        summary: output.summary,
                        reflect: output.reflect,
                        evidence: evidence,
                        currentDate: Date()
                    )
                    #if DEBUG
                    print("[ReflectionTemporal] temporalRepairSucceeded=\(!temporalViolation)")
                    #endif
                } else {
                    #if DEBUG
                    print("[ReflectionTemporal] temporalRepairSucceeded=false")
                    #endif
                }
            } else {
                #if DEBUG
                print("[ReflectionTemporal] temporalRepairAttempted=false")
                print("[ReflectionTemporal] temporalRepairSucceeded=false")
                #endif
            }

            output = Self.withNormalizedTitles(output, dominantTheme: evidence.dominantTheme)

            let needsToneRepair = ReflectionModelOutputQuality.containsBannedAcademicPhrases(output.summary)
                || ReflectionModelOutputQuality.containsBannedAcademicPhrases(output.reflect)
            if needsToneRepair {
                #if DEBUG
                print("[ReflectionTone] repairAttemptStarted=true")
                #endif
                if let toned = try await provider.repairToneWording(
                    title: output.title,
                    summary: output.summary,
                    reflect: output.reflect,
                    evidence: evidence
                ) {
                    output = Self.withNormalizedTitles(toned, dominantTheme: evidence.dominantTheme)
                    #if DEBUG
                    print("[ReflectionTone] repairSucceeded=true")
                    #endif
                } else {
                    #if DEBUG
                    print("[ReflectionTone] repairSucceeded=false")
                    #endif
                }
            } else {
                #if DEBUG
                print("[ReflectionTone] repairAttemptStarted=false")
                #endif
            }

            var validation = validateModelReflectionCard(output, evidence: evidence)
            if !validation.accepted,
               validation.academicToneSummary || validation.academicToneReflect,
               !validation.quizPromptDetected,
               !validation.promptTemplateEchoDetected {
                #if DEBUG
                print("[ReflectionTone] secondPassRepairAttemptStarted=true")
                #endif
                if let toned = try await provider.repairToneWording(
                    title: output.title,
                    summary: output.summary,
                    reflect: output.reflect,
                    evidence: evidence
                ) {
                    output = Self.withNormalizedTitles(toned, dominantTheme: evidence.dominantTheme)
                    validation = validateModelReflectionCard(output, evidence: evidence)
                    #if DEBUG
                    print("[ReflectionTone] secondPassRepairAttemptFinished accepted=\(validation.accepted)")
                    #endif
                }
            }
            if shouldTryTitleRepair(validation: validation),
               let dominantTheme = evidence.dominantTheme,
               let repaired = try await provider.repairTitle(
                   currentTitle: output.title,
                   summary: output.summary,
                   dominantTheme: dominantTheme,
                   evidence: evidence
               ) {
                output = Self.withNormalizedTitles(
                    ModelReflectionOutput(
                        title: repaired,
                        summary: output.summary,
                        reflect: output.reflect,
                        typeLabel: output.typeLabel
                    ),
                    dominantTheme: evidence.dominantTheme
                )
                validation = validateModelReflectionCard(output, evidence: evidence)
            }
            #if DEBUG
            print("[ReflectionQuality] weakTitle=\(validation.weakTitle)")
            print("[ReflectionQuality] weakSummary=\(validation.weakSummary)")
            print("[ReflectionQuality] weakPrompt=\(validation.weakPrompt)")
            print("[ReflectionQuality] academicToneSummary=\(validation.academicToneSummary)")
            print("[ReflectionQuality] academicToneReflect=\(validation.academicToneReflect)")
            print("[ReflectionQuality] quizPromptDetected=\(validation.quizPromptDetected)")
            print("[ReflectionQuality] promptTemplateEchoDetected=\(validation.promptTemplateEchoDetected)")
            print("[ReflectionGrounding] meaningfulOverlap=\(validation.meaningfulOverlap)")
            print("[ReflectionGrounding] themeGroundingPassed=\(validation.themeGroundingPassed)")
            print("[ReflectionGrounding] detectedEvidenceThemes=\(ReflectionModelOutputQuality.detectedThemes(in: evidence.thoughts.map(\.content)).joined(separator: ","))")
            print("[ReflectionModel] completedWithModel=\(validation.accepted)")
            print("[ReflectionModel] validationPassed=\(validation.accepted)")
            #endif
            guard validation.accepted, !temporalViolation else {
                #if DEBUG
                let reason = temporalViolation ? "temporal_grounding_violation" : (validation.reason ?? "validation_failed")
                print("[ReflectionModel] rejectionReason=\(reason)")
                print("[Reflection] reflectionCardAccepted=false")
                #endif
                throw ReflectionProviderError.validationFailed(temporalViolation ? "temporal_grounding_violation" : (validation.reason ?? "model_output_failed_final_validation"))
            }
            #if DEBUG
            print("[ReflectionModel] modelCardAccepted=true")
            print("[ReflectionModel] refinementPath=model-provider")
            print("[ReflectionModel] fallbackContentUsed=false")
            print("[Reflection] reflectionCardAccepted=true")
            #endif
            let finalTitle = Self.withNormalizedTitles(output, dominantTheme: evidence.dominantTheme).title
            let cachedCard = CachedReflectionCard(
                cacheKey: cacheKey,
                card: ModelReflectionOutput(
                    title: finalTitle,
                    summary: output.summary,
                    reflect: output.reflect,
                    typeLabel: output.typeLabel
                ),
                generatedAt: Date(),
                evidenceThoughtIDs: evidence.thoughts.map(\.id).sorted(),
                providerName: provider.providerName,
                promptVersion: provider.promptVersion,
                modelVersion: provider.modelVersion
            )
            ReflectionCardCacheStore.shared.store(cachedCard, refreshMode: refreshMode)
            return MemoryInsightDraft(
                title: finalTitle,
                summary: "\(output.summary)\n\n\(output.reflect)",
                engine: provider.providerName == "apple-foundation" ? .appleFoundation : .llamaLocal,
                cacheKey: cacheKey
            )
        } catch let error as ReflectionProviderError {
            ReflectionCardCacheStore.shared.markFailedAttempt(cacheKey: cacheKey)
            #if DEBUG
            print("[ReflectionModel] called=true")
            print("[ReflectionModel] completedWithModel=false")
            print("[ReflectionModel] validationPassed=false")
            print("[ReflectionModel] rejectionReason=\(error)")
            print("[Reflection] reflectionCardAccepted=false")
            print("[ReflectionModel] modelCardAccepted=false")
            print("[ReflectionModel] refinementPath=model-provider")
            print("[ReflectionModel] fallbackContentUsed=false")
            print("[ReflectionFallback] completedFallbackCardCreated=false")
            if case let .providerUnavailable(reason) = error {
                print("[ReflectionProvider] providerUnavailableReason=\(reason)")
            }
            #endif
            if ReflectionGenerationPolicy.enableReflectionFallbackCards {
                return try await fallback.refineInsight(
                    type: type,
                    draftTitle: draftTitle,
                    draftSummary: draftSummary,
                    evidenceThoughts: evidenceThoughts,
                    refreshMode: refreshMode
                )
            }
            throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughts.map(\.id))
        } catch {
            ReflectionCardCacheStore.shared.markFailedAttempt(cacheKey: cacheKey)
            #if DEBUG
            print("[ReflectionModel] called=true")
            print("[ReflectionModel] completedWithModel=false")
            print("[ReflectionModel] validationPassed=false")
            print("[ReflectionModel] rejectionReason=\(error.localizedDescription)")
            print("[Reflection] reflectionCardAccepted=false")
            print("[ReflectionModel] modelCardAccepted=false")
            print("[ReflectionModel] refinementPath=model-provider")
            print("[ReflectionModel] fallbackContentUsed=false")
            print("[ReflectionFallback] completedFallbackCardCreated=false")
            #endif
            if ReflectionGenerationPolicy.enableReflectionFallbackCards {
                return try await fallback.refineInsight(
                    type: type,
                    draftTitle: draftTitle,
                    draftSummary: draftSummary,
                    evidenceThoughts: evidenceThoughts,
                    refreshMode: refreshMode
                )
            }
            throw ReflectionModelPathFailedError(evidenceThoughtIds: evidenceThoughts.map(\.id))
        }
    }

    private func selectedProvider() throws -> ReflectionModelProvider {
        switch config.provider {
        case .appleFoundation:
            #if DEBUG
            print("[ReflectionModel:SmolLM2] skipped=true reason=provider_not_selected")
            #endif
            return appleProvider
        case .smolLM2:
            guard config.enableSmolLM2Provider else {
                #if DEBUG
                print("[ReflectionModel:SmolLM2] skipped=true reason=provider_disabled")
                #endif
                throw ReflectionProviderError.providerUnavailable("SmolLM2 provider disabled")
            }
            let smolProvider = SmolLM2ReflectionProvider(generationService: generationService)
            guard smolProvider.isAvailable() else {
                #if DEBUG
                print("[ReflectionModel:SmolLM2] skipped=true reason=model_file_missing")
                #endif
                throw ReflectionProviderError.providerUnavailable("SmolLM2 model file missing")
            }
            return smolProvider
        }
    }

    private func validateModelReflectionCard(_ output: ModelReflectionOutput, evidence: ReflectionEvidence) -> ReflectionValidationResult {
        let title = output.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = output.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let reflect = output.reflect.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !summary.isEmpty, !reflect.isEmpty, !evidence.thoughts.isEmpty else {
            return ReflectionValidationResult(
                accepted: false,
                reason: "shape_invalid",
                weakTitle: false,
                weakSummary: false,
                weakPrompt: false,
                academicToneSummary: false,
                academicToneReflect: false,
                quizPromptDetected: false,
                promptTemplateEchoDetected: false,
                meaningfulOverlap: false,
                themeGroundingPassed: false
            )
        }
        let evidenceTexts = evidence.thoughts.map(\.content)
        return ReflectionModelOutputQuality.validateModelReflection(
            parsed: ParsedReflection(
                title: title,
                summary: summary,
                reflect: reflect,
                typeLabel: output.typeLabel.rawValue
            ),
            evidenceTexts: evidenceTexts
        )
    }

    private func shouldTryTitleRepair(validation: ReflectionValidationResult) -> Bool {
        validation.accepted == false &&
        validation.weakTitle &&
        !validation.weakSummary &&
        !validation.weakPrompt &&
        !validation.academicToneSummary &&
        !validation.academicToneReflect &&
        !validation.quizPromptDetected &&
        !validation.promptTemplateEchoDetected &&
        (validation.meaningfulOverlap || validation.themeGroundingPassed)
    }

    private static func withNormalizedTitles(_ output: ModelReflectionOutput, dominantTheme: String?) -> ModelReflectionOutput {
        let normalized = ReflectionModelOutputQuality.normalizeReflectionTitle(output.title)
        let theme = dominantTheme ?? "unknown"
        let planningNormalized = ReflectionModelOutputQuality.normalizePlanningTitle(normalized, dominantTheme: theme)
        return ModelReflectionOutput(
            title: planningNormalized,
            summary: output.summary,
            reflect: output.reflect,
            typeLabel: output.typeLabel
        )
    }

    private static let debugDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy h:mm a"
        return f
    }()
}
