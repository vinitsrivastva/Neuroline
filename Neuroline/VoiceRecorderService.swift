import AVFoundation
import Foundation

enum VoiceRecorderError: LocalizedError {
    case microphonePermissionDenied
    case sessionConfigurationFailed
    case startFailed
    case stopFailed
    case noRecordingURL

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone access is needed to capture voice thoughts."
        case .sessionConfigurationFailed:
            return "Unable to start audio recording right now."
        case .startFailed:
            return "Recording could not be started."
        case .stopFailed:
            return "Recording could not be stopped."
        case .noRecordingURL:
            return "That recording could not be read. Please try again."
        }
    }
}

@MainActor
final class VoiceRecorderService: NSObject {
    private var recorder: AVAudioRecorder?
    private var durationTimer: Timer?
    private(set) var currentRecordingURL: URL?

    private(set) var isRecording = false
    private(set) var recordingDuration: TimeInterval = 0

    // Audio is captured to a local temporary WAV file only.
    // No audio is uploaded and no API keys are used.
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func startRecording() throws {
        guard !isRecording else { return }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            throw VoiceRecorderError.sessionConfigurationFailed
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mindline_voice_\(UUID().uuidString).wav")

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            recorder = try AVAudioRecorder(url: outputURL, settings: settings)
            guard let recorder else {
                throw VoiceRecorderError.startFailed
            }
            recorder.prepareToRecord()
            guard recorder.record() else {
                throw VoiceRecorderError.startFailed
            }

            currentRecordingURL = outputURL
            isRecording = true
            recordingDuration = 0
            startDurationTimer()
        } catch {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            throw (error as? VoiceRecorderError) ?? VoiceRecorderError.startFailed
        }
    }

    func stopRecording() throws -> URL {
        guard isRecording else {
            throw VoiceRecorderError.stopFailed
        }
        guard let recorder else {
            throw VoiceRecorderError.stopFailed
        }

        recorder.stop()
        stopDurationTimer()
        self.recorder = nil
        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        guard let url = currentRecordingURL else {
            throw VoiceRecorderError.noRecordingURL
        }
        return url
    }

    func cancelRecording() {
        recorder?.stop()
        recorder?.deleteRecording()
        recorder = nil
        stopDurationTimer()
        isRecording = false
        recordingDuration = 0
        if let url = currentRecordingURL {
            deleteRecording(at: url)
        }
        currentRecordingURL = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func deleteRecording(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private func startDurationTimer() {
        stopDurationTimer()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.recordingDuration = self.recorder?.currentTime ?? 0
        }
    }

    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
    }
}
