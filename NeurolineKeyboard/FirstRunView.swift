import UIKit

final class FirstRunView: UIView {

    var onOpenApp: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.surfacePanel

        let messageLabel = UILabel()
        messageLabel.text = "Open Neuroline once to prepare your memories for Recall."
        messageLabel.font = UIFont(name: "Manrope-Medium", size: 14) ?? .systemFont(ofSize: 14, weight: .medium)
        messageLabel.textColor = KeyboardColors.textSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        let openButton = UIButton(type: .system)
        openButton.setTitle("Open Neuroline", for: .normal)
        openButton.titleLabel?.font = UIFont(name: "Manrope-SemiBold", size: 14) ?? .systemFont(ofSize: 14, weight: .semibold)
        openButton.setTitleColor(.white, for: .normal)
        openButton.backgroundColor = KeyboardColors.primary
        openButton.layer.cornerRadius = 12
        openButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24)
        openButton.addAction(UIAction { [weak self] _ in
            self?.onOpenApp?()
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [messageLabel, openButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -24),
        ])
    }
}
