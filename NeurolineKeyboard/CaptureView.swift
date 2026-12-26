import UIKit

final class CaptureView: UIView {

    private weak var controller: KeyboardViewController?
    private let repository: KeyboardMemoryRepository
    private let speechService = KeyboardCaptureSpeechService()

    private let textView = UITextView()
    private let micButton = UIButton(type: .system)
    private let saveButton = UIButton(type: .system)
    private let saveInsertButton = UIButton(type: .system)
    private let statusLabel = UILabel()

    private var micWidthConstraint: NSLayoutConstraint?

    init(controller: KeyboardViewController?, repository: KeyboardMemoryRepository) {
        self.controller = controller
        self.repository = repository
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.surfacePanel

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = KeyboardColors.keyBackground
        textView.textColor = KeyboardColors.textPrimary
        textView.font = .systemFont(ofSize: 16, weight: .regular)
        textView.layer.cornerRadius = 10
        textView.layer.borderWidth = 1
        textView.layer.borderColor = KeyboardColors.border.cgColor
        textView.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        textView.isScrollEnabled = true
        textView.keyboardAppearance = .default
        textView.autocorrectionType = .yes
        textView.spellCheckingType = .yes
        textView.accessibilityLabel = "Capture text"
        addSubview(textView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusLabel.textColor = KeyboardColors.textMuted
        statusLabel.text = "Type below or tap mic to speak"
        addSubview(statusLabel)

        configureActionButton(micButton, title: nil, symbol: "mic.fill", filled: false)
        micButton.addTarget(self, action: #selector(toggleMic), for: .touchUpInside)
        micButton.accessibilityLabel = "Speak"
        addSubview(micButton)

        configureActionButton(saveButton, title: "Save", symbol: nil, filled: false)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        addSubview(saveButton)

        configureActionButton(saveInsertButton, title: "Save & Insert", symbol: nil, filled: true)
        saveInsertButton.addTarget(self, action: #selector(saveAndInsertTapped), for: .touchUpInside)
        addSubview(saveInsertButton)

        micWidthConstraint = micButton.widthAnchor.constraint(equalToConstant: 44)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            textView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            textView.heightAnchor.constraint(equalToConstant: 72),

            statusLabel.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 6),
            statusLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor),

            micButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            micButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            micButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            micButton.heightAnchor.constraint(equalToConstant: 36),
            micWidthConstraint!,

            saveButton.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            saveButton.leadingAnchor.constraint(greaterThanOrEqualTo: micButton.trailingAnchor, constant: 8),

            saveInsertButton.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            saveInsertButton.leadingAnchor.constraint(equalTo: saveButton.trailingAnchor, constant: 8),
            saveInsertButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            saveInsertButton.heightAnchor.constraint(equalToConstant: 36),
            saveButton.heightAnchor.constraint(equalToConstant: 36),
        ])

        speechService.onTranscriptUpdate = { [weak self] text in
            self?.textView.text = text
        }
    }

    func didAppear() {
        // Capture tab routes keyboard input into this field.
    }

    func willDisappear() {
        speechService.stop()
        updateMicAppearance(recording: false)
    }

    func insertText(_ text: String) {
        if textView.text.isEmpty {
            textView.text = text
        } else if text == "\n" {
            textView.text += "\n"
        } else {
            textView.text += text
        }
        scrollTextToEnd()
    }

    func deleteBackward() {
        guard !textView.text.isEmpty else { return }
        textView.text.removeLast()
    }

    private func configureActionButton(_ button: UIButton, title: String?, symbol: String?, filled: Bool) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.layer.cornerRadius = 10
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)

        if let symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            button.setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
            button.tintColor = filled ? .white : KeyboardColors.primary
        } else if let title {
            button.setTitle(title, for: .normal)
        }

        if filled {
            button.backgroundColor = KeyboardColors.primary
            button.setTitleColor(.white, for: .normal)
        } else {
            button.backgroundColor = KeyboardColors.keyBackground
            button.setTitleColor(KeyboardColors.textPrimary, for: .normal)
            button.layer.borderWidth = 1
            button.layer.borderColor = KeyboardColors.border.cgColor
        }

        if title != nil {
            button.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        }
    }

    private func scrollTextToEnd() {
        let range = NSRange(location: max(textView.text.count - 1, 0), length: 1)
        textView.scrollRangeToVisible(range)
    }

    private func trimmedText() -> String {
        textView.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @objc private func toggleMic() {
        controller?.playKeyClick()

        if speechService.isRecording {
            speechService.stop()
            updateMicAppearance(recording: false)
            statusLabel.text = "Type below or tap mic to speak"
            return
        }

        KeyboardCaptureSpeechService.requestPermissions { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.statusLabel.text = "Enable Full Access + mic in Settings"
                return
            }
            do {
                try self.speechService.start(existingText: self.textView.text ?? "")
                self.updateMicAppearance(recording: true)
                self.statusLabel.text = "Listening… tap mic to stop"
            } catch {
                self.statusLabel.text = error.localizedDescription
            }
        }
    }

    private func updateMicAppearance(recording: Bool) {
        let symbol = recording ? "stop.fill" : "mic.fill"
        let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        micButton.setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
        micButton.backgroundColor = recording ? UIColor.systemRed.withAlphaComponent(0.18) : KeyboardColors.keyBackground
        micButton.tintColor = recording ? .systemRed : KeyboardColors.primary
    }

    @objc private func saveTapped() {
        controller?.playKeyClick()
        let text = trimmedText()
        guard !text.isEmpty else {
            statusLabel.text = "Enter something to save"
            return
        }
        guard repository.saveCapture(text: text) else {
            statusLabel.text = "Could not save — open Neuroline once"
            return
        }
        clearCapture()
        statusLabel.text = "Saved to Neuroline"
    }

    @objc private func saveAndInsertTapped() {
        controller?.playKeyClick()
        let text = trimmedText()
        guard !text.isEmpty else {
            statusLabel.text = "Enter something to insert"
            return
        }
        _ = repository.saveCapture(text: text)
        controller?.insertTextIntoHost(text)
        clearCapture()
        statusLabel.text = "Saved and inserted"
    }

    private func clearCapture() {
        speechService.stop()
        updateMicAppearance(recording: false)
        textView.text = ""
    }
}
