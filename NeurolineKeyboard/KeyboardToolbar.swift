import UIKit

final class KeyboardToolbar: UIView {

    var onRecall: (() -> Void)?
    var onRecent: (() -> Void)?
    var onCapture: (() -> Void)?

    private let brandLabel = UILabel()
    private let recallButton = UIButton(type: .system)
    private let recentButton = UIButton(type: .system)
    private let captureButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.surfacePanel

        let separator = UIView()
        separator.backgroundColor = KeyboardColors.border
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)
        NSLayoutConstraint.activate([
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),
        ])

        brandLabel.text = "N"
        brandLabel.font = UIFont(name: "Manrope-Bold", size: 18) ?? .boldSystemFont(ofSize: 18)
        brandLabel.textColor = KeyboardColors.primary
        brandLabel.setContentHuggingPriority(.required, for: .horizontal)

        configureButton(recallButton, title: "Recall", tag: 0)
        configureButton(recentButton, title: "Recent", tag: 1)
        configureButton(captureButton, title: "Capture", tag: 2)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 6
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        stack.addArrangedSubview(brandLabel)
        stack.addArrangedSubview(spacer)
        stack.addArrangedSubview(recallButton)
        stack.addArrangedSubview(recentButton)
        stack.addArrangedSubview(captureButton)

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    private func configureButton(_ button: UIButton, title: String, tag: Int) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont(name: "Manrope-Medium", size: 13) ?? .systemFont(ofSize: 13, weight: .medium)
        button.setTitleColor(KeyboardColors.textSecondary, for: .normal)
        button.tag = tag
        button.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        button.layer.cornerRadius = 14
        button.addTarget(self, action: #selector(toolbarTap(_:)), for: .touchUpInside)
    }

    @objc private func toolbarTap(_ sender: UIButton) {
        switch sender.tag {
        case 0: onRecall?()
        case 1: onRecent?()
        case 2: onCapture?()
        default: break
        }
    }

    func updateSelection(_ mode: KeyboardMode) {
        let buttons = [recallButton, recentButton, captureButton]
        let selected: UIButton?
        switch mode {
        case .recall: selected = recallButton
        case .recent: selected = recentButton
        case .capture: selected = captureButton
        default: selected = nil
        }

        for b in buttons {
            if b === selected {
                b.setTitleColor(.white, for: .normal)
                b.backgroundColor = KeyboardColors.primary
            } else {
                b.setTitleColor(KeyboardColors.textSecondary, for: .normal)
                b.backgroundColor = .clear
            }
        }
    }
}
