import Foundation

struct ModelStatusItem: Identifiable {
    let id: String
    let title: String
    let purpose: String
    let statusText: String
    let detail: String?
}

final class ModelStatusService {
    private let generationService: LocalGenerationService

    init(
        generationService: LocalGenerationService = AppServices.shared.localGenerationService
    ) {
        self.generationService = generationService
    }

    func loadStatus() async -> [ModelStatusItem] {
        let appConfig = RemoteConfigService.shared.config
        let whisperExists = Bundle.main.url(forResource: WhisperModelConfig.fileName, withExtension: WhisperModelConfig.fileExtension, subdirectory: "Models") != nil
            || Bundle.main.url(forResource: WhisperModelConfig.fileName, withExtension: WhisperModelConfig.fileExtension) != nil

        let bgeExists = Bundle.main.url(forResource: LlamaEmbeddingModelConfig.fileName, withExtension: LlamaEmbeddingModelConfig.fileExtension, subdirectory: "Models") != nil
            || Bundle.main.url(forResource: LlamaEmbeddingModelConfig.fileName, withExtension: LlamaEmbeddingModelConfig.fileExtension) != nil

        let reflectionStatus: String = appConfig.featureReflectionEnabled ? "Active" : "Unavailable"

        let voiceStatus: String = appConfig.featureVoiceCaptureEnabled
            ? (whisperExists ? "Ready" : "Unavailable")
            : "Unavailable"

        let memoryStatus: String = appConfig.featureMemoryRecallEnabled
            ? (bgeExists ? "Ready" : "Unavailable")
            : "Unavailable"

        let localAnswersStatus: String = reflectionStatus

        let onDeviceStatus = (whisperExists && bgeExists) ? "Active" : "Limited"

        return [
            ModelStatusItem(
                id: "voice",
                title: "Voice transcription",
                purpose: "Turns voice into text on this device.",
                statusText: voiceStatus,
                detail: whisperExists ? nil : "Type instead is always available."
            ),
            ModelStatusItem(
                id: "memory-search",
                title: "Memory search",
                purpose: "Finds related memories by meaning.",
                statusText: memoryStatus,
                detail: bgeExists ? nil : "Local memory search is unavailable."
            ),
            ModelStatusItem(
                id: "local-answer",
                title: "Reflection patterns",
                purpose: "Highlights what keeps returning across your memories.",
                statusText: localAnswersStatus,
                detail: appConfig.featureReflectionEnabled ? nil : "Reflection is currently unavailable."
            ),
            ModelStatusItem(
                id: "on-device-ai",
                title: "Private memory system",
                purpose: "Your memory features stay private on this iPhone.",
                statusText: onDeviceStatus,
                detail: nil
            )
        ]
    }
}
