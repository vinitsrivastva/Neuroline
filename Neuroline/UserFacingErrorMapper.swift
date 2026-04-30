import Foundation

enum UserFacingErrorMapper {
    static func map(_ error: Error) -> AppErrorState {
        if let whisperError = error as? WhisperTranscriptionError {
            switch whisperError {
            case .modelMissing:
                return AppErrorState(message: "Voice transcription model is missing.", actionTitle: "Type instead")
            case .modelLoadFailed, .transcriptionFailed:
                return AppErrorState(message: "Voice transcription is temporarily unavailable.", actionTitle: "Type instead")
            case .invalidAudioFile:
                return AppErrorState(message: "That recording could not be read. Please try again.", actionTitle: nil)
            case .emptyTranscript:
                return AppErrorState(message: "I couldn’t hear enough to create a thought.", actionTitle: "Type instead")
            }
        }

        if let recorderError = error as? VoiceRecorderError {
            switch recorderError {
            case .microphonePermissionDenied:
                return AppErrorState(message: "Microphone access is needed for voice capture.", actionTitle: "Open Settings")
            default:
                return AppErrorState(message: "I couldn’t record audio right now. Please try again.", actionTitle: "Type instead")
            }
        }

        if let generationError = error as? LocalGenerationError {
            switch generationError {
            case .modelMissing, .modelLoadFailed, .modelNotReady, .generationFailed, .emptyOutput:
                return AppErrorState(message: "Memory answers are unavailable right now. Simpler memory answers are still used.", actionTitle: nil)
            case .promptTooLong:
                return AppErrorState(message: "This question is a bit long. Try a shorter one.", actionTitle: nil)
            }
        }

        return AppErrorState(message: "Something went wrong. Please try again.", actionTitle: nil)
    }
}
