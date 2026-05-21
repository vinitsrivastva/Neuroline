import Foundation

/// Validates voice captures so silent / empty recordings are not saved as thoughts.
enum VoiceCaptureTranscriptValidator {
    /// Recordings shorter than this are discarded before transcription.
    static let minimumRecordingDuration: TimeInterval = 0.5

    /// RMS below this (0…1 float samples) is treated as silence.
    private static let silenceRMSThreshold: Float = 0.006

    /// Minimum share of frames that must look like speech (not just noise bursts).
    private static let minimumSpeechActivityRatio: Float = 0.12

    /// Whisper segment no-speech probability above this is treated as non-speech audio.
    private static let maxNoSpeechProbabilityThreshold: Float = 0.55

    /// Low-confidence short outputs are usually noise misread as words.
    private static let lowConfidenceTokenThreshold: Float = 0.32
    private static let veryLowConfidenceTokenThreshold: Float = 0.22

    static func shouldDiscardRecording(duration: TimeInterval, audioURL: URL) -> Bool {
        if duration < minimumRecordingDuration { return true }
        if isSilentAudio(at: audioURL) { return true }
        return speechActivityRatio(at: audioURL) < minimumSpeechActivityRatio
    }

    static func shouldDiscardTranscript(_ text: String, speechConfidence: WhisperSpeechConfidence? = nil) -> Bool {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return true }
        if isMusicOrSoundEffectOnly(cleaned) { return true }
        if isPunctuationOrWhitespaceOnly(cleaned) { return true }
        if matchesBlankMarker(cleaned) { return true }
        if matchesKnownSilenceHallucination(cleaned) { return true }
        if let speechConfidence, lacksSpeechConfidence(cleaned, confidence: speechConfidence) {
            return true
        }
        return false
    }

    private static func lacksSpeechConfidence(_ text: String, confidence: WhisperSpeechConfidence) -> Bool {
        if confidence.maxNoSpeechProbability >= maxNoSpeechProbabilityThreshold {
            return true
        }

        let wordCount = text.split { $0.isWhitespace || $0.isNewline }.count
        let averageTokenProbability = confidence.averageTokenProbability

        if confidence.spokenTokenCount == 0 {
            return true
        }

        if averageTokenProbability < veryLowConfidenceTokenThreshold {
            return true
        }

        if wordCount < 4, averageTokenProbability < lowConfidenceTokenThreshold {
            return true
        }

        return false
    }

    /// Share of 20 ms frames whose energy sits in a speech-like range (filters clicks/hum only).
    private static func speechActivityRatio(at audioURL: URL) -> Float {
        guard let samples = readMonoPCM16Samples(from: audioURL), samples.count > 160 else {
            return 0
        }

        let frameSize = 320 // 20 ms at 16 kHz
        var speechFrames = 0
        var measuredFrames = 0

        var index = 0
        while index + frameSize <= samples.count {
            var framePeak: Float = 0
            var frameSumSquares: Float = 0
            for offset in 0..<frameSize {
                let normalized = Float(samples[index + offset]) / 32_768
                framePeak = max(framePeak, abs(normalized))
                frameSumSquares += normalized * normalized
            }

            let frameRMS = sqrt(frameSumSquares / Float(frameSize))
            let looksLikeSpeech = framePeak >= 0.02 && frameRMS >= 0.008 && frameRMS <= 0.35
            if looksLikeSpeech {
                speechFrames += 1
            }
            measuredFrames += 1
            index += frameSize
        }

        guard measuredFrames > 0 else { return 0 }
        return Float(speechFrames) / Float(measuredFrames)
    }

    // MARK: - Audio

    static func isSilentAudio(at audioURL: URL) -> Bool {
        guard let samples = readMonoPCM16Samples(from: audioURL), !samples.isEmpty else {
            return true
        }

        var sumSquares: Float = 0
        var peak: Float = 0
        for sample in samples {
            let normalized = Float(sample) / 32_768
            let magnitude = abs(normalized)
            peak = max(peak, magnitude)
            sumSquares += normalized * normalized
        }

        let rms = sqrt(sumSquares / Float(samples.count))
        return peak < 0.01 && rms < silenceRMSThreshold
    }

    private static func readMonoPCM16Samples(from audioURL: URL) -> [Int16]? {
        guard let data = try? Data(contentsOf: audioURL, options: [.mappedIfSafe]),
              data.count > 44,
              String(data: data.subdata(in: 0..<4), encoding: .ascii) == "RIFF",
              String(data: data.subdata(in: 8..<12), encoding: .ascii) == "WAVE"
        else { return nil }

        var dataOffset: Int?
        var dataSize: Int?
        var channels: UInt16?
        var sampleRate: UInt32?
        var bitsPerSample: UInt16?

        var cursor = 12
        while cursor + 8 <= data.count {
            guard let chunkID = String(data: data.subdata(in: cursor..<(cursor + 4)), encoding: .ascii) else { break }
            let chunkSize = Int(readUInt32LE(data, at: cursor + 4))
            let chunkDataStart = cursor + 8
            let chunkDataEnd = chunkDataStart + chunkSize
            guard chunkDataEnd <= data.count else { break }

            if chunkID == "fmt ", chunkSize >= 16 {
                let audioFormat = readUInt16LE(data, at: chunkDataStart)
                channels = readUInt16LE(data, at: chunkDataStart + 2)
                sampleRate = readUInt32LE(data, at: chunkDataStart + 4)
                bitsPerSample = readUInt16LE(data, at: chunkDataStart + 14)
                guard audioFormat == 1 else { return nil }
            } else if chunkID == "data", chunkSize > 0 {
                dataOffset = chunkDataStart
                dataSize = chunkSize
                break
            }

            cursor = chunkDataEnd + (chunkSize % 2)
        }

        guard let dataOffset,
              let dataSize,
              channels == 1,
              sampleRate == 16_000,
              bitsPerSample == 16,
              dataOffset + dataSize <= data.count
        else { return nil }

        let sampleCount = dataSize / MemoryLayout<Int16>.size
        var samples = [Int16](repeating: 0, count: sampleCount)
        _ = samples.withUnsafeMutableBytes { buffer in
            data.copyBytes(to: buffer, from: dataOffset..<(dataOffset + dataSize))
        }
        return samples
    }

    private static func readUInt16LE(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    // MARK: - Transcript text

    /// Whisper often emits ♪♪, [Music], or similar for noise/non-speech audio.
    private static func isMusicOrSoundEffectOnly(_ text: String) -> Bool {
        let lowercased = text.lowercased()
        let textualMarkers = [
            "[music]",
            "(music)",
            "music",
            "[applause]",
            "(applause)",
            "applause",
            "[laughter]",
            "(laughter)",
            "laughter",
            "background music",
            "sound of music",
        ]
        if textualMarkers.contains(lowercased) { return true }

        var letterCount = 0
        var digitCount = 0
        var musicSymbolCount = 0

        for scalar in text.unicodeScalars {
            if isMusicalNoteScalar(scalar) {
                musicSymbolCount += 1
            } else if CharacterSet.letters.contains(scalar) {
                letterCount += 1
            } else if CharacterSet.decimalDigits.contains(scalar) {
                digitCount += 1
            }
        }

        if musicSymbolCount >= 1, letterCount < 3 {
            return true
        }

        if musicSymbolCount >= 2 {
            return true
        }

        if musicSymbolCount > 0, digitCount > 0, letterCount == 0 {
            return true
        }

        return false
    }

    private static func isMusicalNoteScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x2669...0x266F,       // ♩ ♪ ♫ ♬ ♭ ♮ ♯
             0x1D100...0x1D1DD,    // Musical notation block
             0x1F3A4, 0x1F3A7,     // microphone, headphone
             0x1F3B5, 0x1F3B6,     // 🎵 🎶
             0x1F508...0x1F50A:    // speaker icons
            return true
        default:
            return scalar.properties.generalCategory == .otherSymbol
                && (scalar.value == 0x266A || scalar.value == 0x266B)
        }
    }

    private static func isPunctuationOrWhitespaceOnly(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { scalar in
            CharacterSet.whitespacesAndNewlines.contains(scalar)
                || CharacterSet.punctuationCharacters.contains(scalar)
        }
    }

    private static func normalizedToken(_ text: String) -> String {
        let withoutMusicSymbols = String(
            text.unicodeScalars.filter { !isMusicalNoteScalar($0) }
        )
        return withoutMusicSymbols
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "[", with: "")
            .replacingOccurrences(of: "]", with: "")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "?", with: "")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
    }

    private static func matchesBlankMarker(_ text: String) -> Bool {
        let token = normalizedToken(text)
        let blankMarkers: Set<String> = [
            "blankaudio",
            "blank",
            "nospeech",
            "emptyaudio",
            "emptytranscript",
            "silence",
            "inaudible",
            "music",
            "applause",
        ]
        return blankMarkers.contains(token)
    }

    /// Short phrases Whisper often emits for near-silent input.
    private static func matchesKnownSilenceHallucination(_ text: String) -> Bool {
        let token = normalizedToken(text)
        let hallucinations: Set<String> = [
            "you",
            "the",
            "a",
            "an",
            "and",
            "so",
            "um",
            "uh",
            "hmm",
            "bye",
            "thanks",
            "thankyou",
            "thanksforwatching",
            "thankyouforwatching",
            "subtitlesby",
            "subtitle",
            "subscribe",
        ]
        return hallucinations.contains(token)
    }
}
