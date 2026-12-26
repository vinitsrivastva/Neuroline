import UIKit

enum KeyboardMode {
    case keyboard, recall, recent, capture
}

final class KeyboardRootView: UIView, UIInputViewAudioFeedback {

    var enableInputClicksWhenVisible: Bool { true }

    private weak var controller: KeyboardViewController?
    private let repository: KeyboardMemoryRepository

    private let toolbar = KeyboardToolbar()
    private let standardKeyboard: StandardKeyboardView
    private lazy var recallView = RecallView(controller: controller, repository: repository)
    private lazy var recentView = RecentView(controller: controller, repository: repository)
    private lazy var captureView = CaptureView(controller: controller, repository: repository)
    private lazy var captureStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [captureView, standardKeyboard])
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private var currentPanel: UIView?
    private var currentMode: KeyboardMode = .keyboard

    init(controller: KeyboardViewController, repository: KeyboardMemoryRepository) {
        self.controller = controller
        self.repository = repository
        self.standardKeyboard = StandardKeyboardView(controller: controller)
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.background

        toolbar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toolbar)

        standardKeyboard.translatesAutoresizingMaskIntoConstraints = false
        addSubview(standardKeyboard)
        currentPanel = standardKeyboard

        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 44),

            standardKeyboard.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            standardKeyboard.leadingAnchor.constraint(equalTo: leadingAnchor),
            standardKeyboard.trailingAnchor.constraint(equalTo: trailingAnchor),
            standardKeyboard.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        captureView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            captureView.heightAnchor.constraint(equalToConstant: 132),
        ])

        toolbar.onRecall = { [weak self] in self?.controller?.switchToMode(.recall) }
        toolbar.onRecent = { [weak self] in self?.controller?.switchToMode(.recent) }
        toolbar.onCapture = { [weak self] in self?.controller?.switchToMode(.capture) }
    }

    func switchMode(_ mode: KeyboardMode) {
        if currentMode == .capture, mode != .capture {
            captureView.willDisappear()
        }
        currentMode = mode

        currentPanel?.removeFromSuperview()
        currentPanel = nil

        let panel: UIView
        switch mode {
        case .keyboard:
            panel = standardKeyboard
        case .recall:
            recallView.didAppear()
            panel = recallView
        case .recent:
            recentView.didAppear()
            panel = recentView
        case .capture:
            captureView.didAppear()
            panel = captureStack
        }

        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        currentPanel = panel

        toolbar.updateSelection(mode)
    }

    func insertCaptureText(_ text: String) {
        captureView.insertText(text)
    }

    func deleteCaptureBackward() {
        captureView.deleteBackward()
    }
}
