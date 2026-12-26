import Foundation

enum WhisperModelConfig {
    static let fileName = "ggml-base.en"
    static let fileExtension = "bin"
}

enum WhisperTranscriptionError: LocalizedError {
    case modelMissing
    case modelLoadFailed
    case invalidAudioFile
    case transcriptionFailed
    case emptyTranscript

    var errorDescription: String? {
        switch self {
        case .modelMissing:
            return "Private transcription is unavailable."
        case .modelLoadFailed:
            return "Unable to start private transcription."
        case .invalidAudioFile:
            return "Audio file is invalid. Please provide 16 kHz mono 16-bit PCM WAV."
        case .transcriptionFailed:
            return "Private transcription failed."
        case .emptyTranscript:
            return "No speech detected in this audio."
        }
    }
}

/// Fully on-device whisper.cpp transcription service.
/// Audio is never uploaded, no network call is used, and no API key is required.
actor WhisperCppTranscriptionService {
    private let bridge = WhisperCppBridge()
    private var modelLoaded = false
    private var isTranscribing = false

    var isReady: Bool {
        modelLoaded
    }

    func prepare() async throws {
        if modelLoaded {
            return
        }

        let modelPath = try Self.resolveBundledModelPath()
        let didLoad = try await Task.detached(priority: .userInitiated) { [bridge] in
            bridge.initModel(withPath: modelPath)
        }.value

        guard didLoad else {
            throw WhisperTranscriptionError.modelLoadFailed
        }

        modelLoaded = true
#if DEBUG
        print("Whisper model loaded: \(WhisperModelConfig.fileName).\(WhisperModelConfig.fileExtension)")
        print("Whisper runtime model path: \(modelPath)")
#endif
    }

    func transcribe(audioURL: URL) async throws -> WhisperTranscriptionOutput {
        try await prepare()

        guard !isTranscribing else {
            throw WhisperTranscriptionError.transcriptionFailed
        }
        guard audioURL.isFileURL else {
            throw WhisperTranscriptionError.invalidAudioFile
        }

        let path = audioURL.path
        guard FileManager.default.fileExists(atPath: path) else {
            throw WhisperTranscriptionError.invalidAudioFile
        }

        guard try Self.validateWavFile(at: audioURL) else {
            throw WhisperTranscriptionError.invalidAudioFile
        }

        isTranscribing = true
        defer { isTranscribing = false }

        let metrics = try await Task.detached(priority: .userInitiated) { [bridge] in
            bridge.transcribeAudioWithMetrics(atPath: path)
        }.value

        guard let metrics else {
            throw WhisperTranscriptionError.emptyTranscript
        }

        let transcript = metrics.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let confidence = WhisperSpeechConfidence(
            averageTokenProbability: metrics.averageTokenProbability,
            maxNoSpeechProbability: metrics.maxNoSpeechProbability,
            spokenTokenCount: metrics.spokenTokenCount
        )

        if VoiceCaptureTranscriptValidator.shouldDiscardTranscript(transcript, speechConfidence: confidence) {
            throw WhisperTranscriptionError.emptyTranscript
        }

        return WhisperTranscriptionOutput(text: transcript, speechConfidence: confidence)
    }

    func unload() {
        bridge.releaseModel()
        modelLoaded = false
        isTranscribing = false
    }

    private static func resolveBundledModelPath() throws -> String {
        let modelPathInModelsDirectory = Bundle.main.path(
            forResource: WhisperModelConfig.fileName,
            ofType: WhisperModelConfig.fileExtension,
            inDirectory: "Models"
        )

        let modelPathAtBundleRoot = Bundle.main.path(
            forResource: WhisperModelConfig.fileName,
            ofType: WhisperModelConfig.fileExtension
        )

        guard let modelPath = modelPathInModelsDirectory ?? modelPathAtBundleRoot else {
            throw WhisperTranscriptionError.modelMissing
        }
        return modelPath
    }

    private static func validateWavFile(at audioURL: URL) throws -> Bool {
        let data = try Data(contentsOf: audioURL, options: [.mappedIfSafe])
        guard data.count > 44 else {
            return false
        }

        guard string(from: data, range: 0..<4) == "RIFF",
              string(from: data, range: 8..<12) == "WAVE" else {
            return false
        }

        var channels: UInt16?
        var sampleRate: UInt32?
        var bitsPerSample: UInt16?
        var foundDataChunk = false

        var cursor = 12
        while cursor + 8 <= data.count {
            guard let chunkID = string(from: data, range: cursor..<(cursor + 4)) else {
                return false
            }
            let chunkSize = Int(readUInt32(from: data, range: (cursor + 4)..<(cursor + 8)))
            let chunkDataStart = cursor + 8
            let chunkDataEnd = chunkDataStart + chunkSize
            guard chunkDataEnd <= data.count else {
                return false
            }

            if chunkID == "fmt ", chunkSize >= 16 {
                let audioFormat = UInt16(littleEndian: readUInt16(from: data, range: chunkDataStart..<(chunkDataStart + 2)))
                channels = UInt16(littleEndian: readUInt16(from: data, range: (chunkDataStart + 2)..<(chunkDataStart + 4)))
                sampleRate = UInt32(littleEndian: readUInt32(from: data, range: (chunkDataStart + 4)..<(chunkDataStart + 8)))
                bitsPerSample = UInt16(littleEndian: readUInt16(from: data, range: (chunkDataStart + 14)..<(chunkDataStart + 16)))
                guard audioFormat == 1 else {
                    return false
                }
            } else if chunkID == "data", chunkSize > 0 {
                foundDataChunk = true
                break
            }

            let paddedSize = chunkSize + (chunkSize % 2)
            cursor = chunkDataStart + paddedSize
        }

        return foundDataChunk &&
            channels == 1 &&
            sampleRate == 16_000 &&
            bitsPerSample == 16
    }

    private static func readUInt16(from data: Data, range: Range<Int>) -> UInt16 {
        var value: UInt16 = 0
        _ = withUnsafeMutableBytes(of: &value) { data.copyBytes(to: $0, from: range) }
        return value
    }

    private static func readUInt32(from data: Data, range: Range<Int>) -> UInt32 {
        var value: UInt32 = 0
        _ = withUnsafeMutableBytes(of: &value) { data.copyBytes(to: $0, from: range) }
        return value
    }

    private static func string(from data: Data, range: Range<Int>) -> String? {
        guard range.lowerBound >= 0, range.upperBound <= data.count else {
            return nil
        }
        return String(data: data.subdata(in: range), encoding: .ascii)
    }
}
