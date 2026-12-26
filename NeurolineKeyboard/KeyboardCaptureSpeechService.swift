import AVFoundation
import Speech

final class KeyboardCaptureSpeechService {

    enum SpeechError: LocalizedError {
        case notAuthorized
        case recognizerUnavailable
        case audioSessionFailed
        case engineFailed

        var errorDescription: String? {
            switch self {
            case .notAuthorized: return "Speech or microphone access was denied."
            case .recognizerUnavailable: return "On-device speech recognition is unavailable."
            case .audioSessionFailed: return "Could not access the microphone."
            case .engineFailed: return "Could not start audio capture."
            }
        }
    }

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    private(set) var isRecording = false
    private var prefixText = ""

    var onTranscriptUpdate: ((String) -> Void)?

    static func requestPermissions(completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { speechStatus in
            AVAudioSession.sharedInstance().requestRecordPermission { micGranted in
                DispatchQueue.main.async {
                    completion(speechStatus == .authorized && micGranted)
                }
            }
        }
    }

    func start(existingText: String) throws {
        guard !isRecording else { return }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            throw SpeechError.notAuthorized
        }
        guard speechRecognizer?.isAvailable == true else {
            throw SpeechError.recognizerUnavailable
        }

        stop()

        prefixText = existingText.trimmingCharacters(in: .whitespacesAndNewlines)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if #available(iOS 13.0, *) {
            request.requiresOnDeviceRecognition = speechRecognizer?.supportsOnDeviceRecognition ?? false
        }
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        audioEngine.prepare()
        guard (try? audioEngine.start()) != nil else {
            inputNode.removeTap(onBus: 0)
            throw SpeechError.engineFailed
        }

        recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let spoken = result.bestTranscription.formattedString
                let combined: String
                if self.prefixText.isEmpty {
                    combined = spoken
                } else if spoken.isEmpty {
                    combined = self.prefixText
                } else {
                    combined = self.prefixText + " " + spoken
                }
                DispatchQueue.main.async {
                    self.onTranscriptUpdate?(combined)
                }
            }
            if error != nil || (result?.isFinal ?? false) {
                DispatchQueue.main.async {
                    self.stop()
                }
            }
        }

        isRecording = true
    }

    func stop() {
        guard isRecording else { return }
        isRecording = false

        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        recognitionRequest = nil
        recognitionTask = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
