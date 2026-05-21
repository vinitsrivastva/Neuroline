import Foundation

struct WhisperSpeechConfidence: Sendable {
    let averageTokenProbability: Float
    let maxNoSpeechProbability: Float
    let spokenTokenCount: Int
}

struct WhisperTranscriptionOutput: Sendable {
    let text: String
    let speechConfidence: WhisperSpeechConfidence
}
