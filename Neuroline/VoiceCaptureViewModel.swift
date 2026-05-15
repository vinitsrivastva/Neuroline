import Foundation
import Combine
import UIKit

enum VoiceCaptureState: Equatable {
    case idle
    case requestingPermission
    case preparingModel
    case recording
    case transcribing
    case transcribed
    case failed(String)
}

@MainActor
final class VoiceCaptureViewModel: ObservableObject {
    @Published var state: VoiceCaptureState = .idle {
        didSet { syncDerivedState() }
    }
    @Published var transcriptText = ""
    @Published var errorMessage: String?
    @Published var saveStatusMessage: String?
    /// Secondary line while related memories connect (capture screen only).
    @Published var memoryConnectionStatusMessage: String?
    @Published var isSavingThought = false
    @Published var recordingDuration: TimeInterval = 0
    @Published var isRecording = false
    @Published var isTranscribing = false
    @Published var isPreparingModel = false
    @Published var isTypedCapturePresented = false
    /// Prefills the Write/Paste sheet (clipboard for Paste).
    @Published var typedCaptureSeedText: String?
    @Published var lastAudioURL: URL?
    @Published var showUpgradePaywall = false
    /// Prevents saving the same transcription more than once until the user records again.
    @Published private(set) var hasSavedCurrentTranscript = false

    private let recorderService: VoiceRecorderService
    private let whisperService: WhisperCppTranscriptionService
    private let thoughtRepository: ThoughtRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    private var cancellables = Set<AnyCancellable>()
    /// Latest thought saved from this screen; used to reconcile memory-connection notifications if the user stays on capture.
    private var lastCaptureSavedThoughtId: String?

    init(
        recorderService: VoiceRecorderService? = nil,
        whisperService: WhisperCppTranscriptionService? = nil,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine = AppServices.shared.thoughtEnrichmentEngine
    ) {
        self.recorderService = recorderService ?? VoiceRecorderService()
        self.whisperService = whisperService ?? WhisperCppTranscriptionService()
        self.thoughtRepository = thoughtRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
        syncDerivedState()

        NotificationCenter.default.publisher(for: .thoughtMemoryProcessingFinished)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self else { return }
                guard let thoughtId = notification.userInfo?[ThoughtMemoryProcessingNotificationKey.thoughtId] as? String else { return }
                guard thoughtId == lastCaptureSavedThoughtId else { return }
                let success = (notification.userInfo?[ThoughtMemoryProcessingNotificationKey.success] as? Bool) ?? false
                if success {
                    memoryConnectionStatusMessage = "Memory connected"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                        guard self?.lastCaptureSavedThoughtId == thoughtId else { return }
                        self?.memoryConnectionStatusMessage = nil
                    }
                } else {
                    memoryConnectionStatusMessage = nil
                }
            }
            .store(in: &cancellables)
    }

    var canTapMic: Bool {
        !isPreparingModel && !isTranscribing
    }

    // Recorder audio stays local; whisper.cpp transcription runs on-device.
    // No network calls and no API keys are used in this flow.
    func onAppear() {
        Task {
            do {
                try await whisperService.prepare()
            } catch {
                errorMessage = mapErrorToMessage(error)
            }
        }
    }

    func handleMicTap() {
        switch state {
        case .idle, .transcribed:
            Task { await startRecording() }
        case .recording:
            Task { await stopAndTranscribe() }
        case .failed:
            clearError()
            state = .idle
            Task { await startRecording() }
        case .requestingPermission, .preparingModel, .transcribing:
            break
        }
    }

    func startRecording() async {
        clearError()
        state = .requestingPermission

        let granted = await recorderService.requestPermission()
        guard granted else {
            fail(with: "Microphone access is needed for voice capture.")
            return
        }

        if !(await whisperService.isReady) {
            state = .preparingModel
            do {
                try await whisperService.prepare()
            } catch {
                fail(with: mapErrorToMessage(error))
                return
            }
        }

        do {
            try recorderService.startRecording()
            transcriptText = ""
            recordingDuration = 0
            state = .recording
            startDurationSync()
        } catch {
            fail(with: mapErrorToMessage(error))
        }
    }

    func stopAndTranscribe() async {
        guard state == .recording else { return }

        let audioURL: URL
        do {
            audioURL = try recorderService.stopRecording()
            recordingDuration = recorderService.recordingDuration
            lastAudioURL = audioURL
        } catch {
            fail(with: mapErrorToMessage(error))
            return
        }

        state = .transcribing
        do {
            let transcript = try await whisperService.transcribe(audioURL: audioURL)
            let cleanedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if isBlankTranscriptMarker(cleanedTranscript) {
                // Treat blank audio as a no-op: discard and return to ready state.
                recorderService.deleteRecording(at: audioURL)
                transcriptText = ""
                saveStatusMessage = nil
                lastAudioURL = nil
                clearError()
                state = .idle
                return
            }
            transcriptText = cleanedTranscript
            hasSavedCurrentTranscript = false
            state = .transcribed
            recorderService.deleteRecording(at: audioURL)
            lastAudioURL = nil
            await presentPaywallIfThoughtQuotaReached()
        } catch {
            if let whisperError = error as? WhisperTranscriptionError, whisperError == .emptyTranscript {
                // Silent discard for empty/blank captures.
                recorderService.deleteRecording(at: audioURL)
                transcriptText = ""
                saveStatusMessage = nil
                lastAudioURL = nil
                clearError()
                state = .idle
                return
            }
            fail(with: mapErrorToMessage(error))
        }
    }

    func recordAgain() {
        if let lastAudioURL {
            recorderService.deleteRecording(at: lastAudioURL)
        }
        transcriptText = ""
        recordingDuration = 0
        lastAudioURL = nil
        saveStatusMessage = nil
        memoryConnectionStatusMessage = nil
        lastCaptureSavedThoughtId = nil
        hasSavedCurrentTranscript = false
        clearError()
        state = .idle
    }

    func clearError() {
        errorMessage = nil
        if case .failed = state {
            state = .idle
        }
    }

    func typeInstead() {
        typedCaptureSeedText = nil
        isTypedCapturePresented = true
    }

    func pasteInstead() {
        let pasted = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !pasted.isEmpty else {
            MemoryToastCenter.shared.showError("Nothing to paste. Copy text first, then try again.")
            return
        }
        typedCaptureSeedText = pasted
        isTypedCapturePresented = true
    }

    func clearTypedCaptureSeed() {
        typedCaptureSeedText = nil
    }

    var canSaveTranscribedThought: Bool {
        state == .transcribed && !isSavingThought && !hasSavedCurrentTranscript
    }

    func saveThought() {
        guard canSaveTranscribedThought else { return }
        let content = transcriptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isBlankTranscriptMarker(content) else {
            let message = "I couldn't save this thought locally. Please try again."
            errorMessage = message
            MemoryToastCenter.shared.showError(message)
            state = .failed(message)
            return
        }

        #if DEBUG
        print("save tapped main_thread=\(Thread.isMainThread)")
        #endif

        let transcriptBackup = transcriptText
        isSavingThought = true
        hasSavedCurrentTranscript = true
        saveStatusMessage = nil
        memoryConnectionStatusMessage = nil
        transcriptText = ""
        state = .transcribing

        Task {
            #if DEBUG
            print("DB save started main_thread=\(Thread.isMainThread)")
            #endif

            defer { isSavingThought = false }

            do {
                let canSave = try await canSaveMoreThoughtsUnderFreePlan()
                guard canSave else {
                    let message = "You’ve reached your Free Starter memory space. Upgrade to capture more thoughts privately."
                    CrashReportingService.shared.log("capture_save_blocked_thought_quota")
                    restoreTranscriptForRetry(transcriptBackup)
                    errorMessage = message
                    MemoryToastCenter.shared.showError(message)
                    showUpgradePaywall = true
                    return
                }

                let savedThought = try await thoughtRepository.createThought(
                    content: content,
                    source: .voice,
                    type: .thought,
                    tags: [],
                    summary: nil,
                    voiceNote: nil,
                    attachment: nil
                )
                #if DEBUG
                print("DB save completed thoughtId=\(savedThought.id) main_thread=\(Thread.isMainThread)")
                print("Saved thought id=\(savedThought.id) source=\(savedThought.source.rawValue) type=\(savedThought.type.rawValue) tags=\(savedThought.tags.joined(separator: ",")) createdAt=\(savedThought.createdAt.timeIntervalSince1970)")
                #endif

                thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: savedThought.id)

                if let lastAudioURL {
                    recorderService.deleteRecording(at: lastAudioURL)
                }
                lastAudioURL = nil
                lastCaptureSavedThoughtId = savedThought.id
                MemoryToastCenter.shared.showSuccess()

                NotificationCenter.default.post(
                    name: .thoughtsDidChange,
                    object: nil,
                    userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
                )

                resetToReadyForNextCapture()

                #if DEBUG
                print("post-save UI updated; background pipeline queued main_thread=\(Thread.isMainThread)")
                #endif
            } catch {
                restoreTranscriptForRetry(transcriptBackup)
                let message = "I couldn’t save this locally. Please try again."
                errorMessage = message
                MemoryToastCenter.shared.showError(message)
                state = .failed(message)
            }
        }
    }

    /// Clears the capture UI so the user can record again immediately after a successful save.
    private func resetToReadyForNextCapture() {
        transcriptText = ""
        recordingDuration = 0
        saveStatusMessage = nil
        memoryConnectionStatusMessage = nil
        errorMessage = nil
        hasSavedCurrentTranscript = false
        state = .idle
    }

    private func restoreTranscriptForRetry(_ transcript: String) {
        transcriptText = transcript
        hasSavedCurrentTranscript = false
        state = .transcribed
    }

    private func presentPaywallIfThoughtQuotaReached() async {
        do {
            let canSave = try await canSaveMoreThoughtsUnderFreePlan()
            guard !canSave else { return }
            showUpgradePaywall = true
        } catch {
            // Keep capture flow resilient; quota check failure should not break transcription UX.
        }
    }

    private func canSaveMoreThoughtsUnderFreePlan() async throws -> Bool {
        let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        let rc = await MainActor.run { RemoteConfigService.shared.config }
        let currentCount = try await thoughtRepository.countThoughts()
        return PlanLimitsProvider.canAddThought(currentCount: currentCount, isPro: isPro, config: rc)
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let minutes = total / 60
        let remaining = total % 60
        return "\(minutes):" + String(format: "%02d", remaining)
    }

    private func fail(with message: String) {
        errorMessage = message
        state = .failed(message)
    }

    private func startDurationSync() {
        Task {
            while state == .recording {
                recordingDuration = recorderService.recordingDuration
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }

    private func mapErrorToMessage(_ error: Error) -> String {
        if let recorderError = error as? VoiceRecorderError {
            return recorderError.errorDescription ?? "Something went wrong while recording. Please try again."
        }

        if let whisperError = error as? WhisperTranscriptionError {
            switch whisperError {
            case .modelMissing:
                return "Voice transcription model is missing."
            case .invalidAudioFile:
                return "That recording could not be read. Please try again."
            case .emptyTranscript:
                return "I couldn't hear enough to create a thought. Please try again."
            case .transcriptionFailed, .modelLoadFailed:
                return "Something went wrong with private transcription. Please try again."
            }
        }

        if (error as NSError).domain == NSOSStatusErrorDomain {
            return "Microphone access is needed for voice capture."
        }

        return "Something went wrong with private transcription. Please try again."
    }

    private func syncDerivedState() {
        isRecording = (state == .recording)
        isTranscribing = (state == .transcribing)
        isPreparingModel = (state == .preparingModel)
    }

    private func isBlankTranscriptMarker(_ text: String) -> Bool {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return true }
        let normalized = cleaned
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "[", with: "")
            .replacingOccurrences(of: "]", with: "")
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
        let blankMarkers: Set<String> = [
            "blankaudio",
            "nospeech",
            "emptyaudio",
            "emptytranscript",
            "silence"
        ]
        return blankMarkers.contains(normalized)
    }
}
