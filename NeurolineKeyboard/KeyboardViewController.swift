import UIKit

final class KeyboardViewController: UIInputViewController {

    private var rootView: KeyboardRootView!
    private var heightConstraint: NSLayoutConstraint?
    private let repository = KeyboardMemoryRepository()
    private let keyHaptic = UIImpactFeedbackGenerator(style: .light)

    private var currentMode: KeyboardMode = .keyboard {
        didSet { rootView.switchMode(currentMode) }
    }

    override func loadView() {
        let inputView = KeyboardInputChrome(frame: .zero, inputViewStyle: .keyboard)
        inputView.allowsSelfSizing = true
        view = inputView
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        rootView = KeyboardRootView(
            controller: self,
            repository: repository
        )
        rootView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootView)

        NSLayoutConstraint.activate([
            rootView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rootView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rootView.topAnchor.constraint(equalTo: view.topAnchor),
            rootView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let h = view.heightAnchor.constraint(equalToConstant: 300)
        h.priority = .defaultHigh
        h.isActive = true
        heightConstraint = h
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateHeight(for: .keyboard)
        keyHaptic.prepare()
    }

    func updateHeight(for mode: KeyboardMode) {
        let height: CGFloat
        switch mode {
        case .keyboard: height = 300
        case .recall, .recent: height = 320
        case .capture: height = 432
        }
        heightConstraint?.constant = height
    }

    func insertTextAction(_ text: String) {
        if currentMode == .capture {
            rootView.insertCaptureText(text)
            return
        }
        textDocumentProxy.insertText(text)
    }

    func deleteBackwardAction() {
        if currentMode == .capture {
            rootView.deleteCaptureBackward()
            return
        }
        textDocumentProxy.deleteBackward()
    }

    func insertTextIntoHost(_ text: String) {
        textDocumentProxy.insertText(text)
    }

    func playKeyClick() {
        UIDevice.current.playInputClick()
        keyHaptic.impactOccurred(intensity: 0.9)
        keyHaptic.prepare()
    }

    func switchToMode(_ mode: KeyboardMode) {
        currentMode = mode
        updateHeight(for: mode)
    }

    func switchToKeyboard() {
        currentMode = .keyboard
        updateHeight(for: .keyboard)
    }

    func nextKeyboard() {
        advanceToNextInputMode()
    }

    func openNeuroline(path: String = "") {
        guard let url = URL(string: "neuroline://\(path)") else { return }
        UserDefaults(suiteName: SharedContainer.appGroupIdentifier)?
            .set(true, forKey: KeyboardCaptureLaunch.pendingKey)

        var responder: UIResponder? = self
        while let r = responder {
            if let application = r as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = r.next
        }

        let selector = NSSelectorFromString("openURL:")
        responder = self
        while let r = responder {
            if r.responds(to: selector) {
                r.perform(selector, with: url)
                return
            }
            responder = r.next
        }
    }
}

final class KeyboardInputChrome: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

enum KeyboardCaptureLaunch {
    static let pendingKey = "neuroline.keyboard.pendingCapture"
}
