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
        let whisperExists = Bundle.main.url(forResource: WhisperModelConfig.fileName, withExtension: WhisperModelConfig.fileExtension, subdirectory: "Models") != nil
            || Bundle.main.url(forResource: WhisperModelConfig.fileName, withExtension: WhisperModelConfig.fileExtension) != nil

        let bgeExists = Bundle.main.url(forResource: LlamaEmbeddingModelConfig.fileName, withExtension: LlamaEmbeddingModelConfig.fileExtension, subdirectory: "Models") != nil
            || Bundle.main.url(forResource: LlamaEmbeddingModelConfig.fileName, withExtension: LlamaEmbeddingModelConfig.fileExtension) != nil

        let smolExists = Bundle.main.url(forResource: LlamaGenerationModelConfig.fileName, withExtension: LlamaGenerationModelConfig.fileExtension, subdirectory: "Models") != nil
            || Bundle.main.url(forResource: LlamaGenerationModelConfig.fileName, withExtension: LlamaGenerationModelConfig.fileExtension) != nil

        let localAnswersStatus: String
        if generationService.modelIdentifier == "template-fallback" {
            localAnswersStatus = smolExists ? "Simpler answers active" : "Unavailable"
        } else {
            localAnswersStatus = smolExists ? "Ready" : "Simpler answers active"
        }

        let voiceStatus = whisperExists ? "Ready" : "Unavailable"
        let memoryStatus = bgeExists ? "Ready" : "Unavailable"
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
                title: "Memory answers",
                purpose: "Creates short answers from your saved memories.",
                statusText: localAnswersStatus,
                detail: localAnswersStatus == "Ready" ? nil : "Recall still works with simpler answers."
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
