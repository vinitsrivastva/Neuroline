import UIKit

final class InsertOverlay: UIView {

    var onInsert: (() -> Void)?
    var onCopy: (() -> Void)?
    var onBack: (() -> Void)?

    private let memory: KeyboardMemory

    init(memory: KeyboardMemory) {
        self.memory = memory
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.surfacePanel

        let titleLabel = UILabel()
        titleLabel.text = memory.displayTitle
        titleLabel.font = UIFont(name: "Manrope-SemiBold", size: 15) ?? .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = KeyboardColors.textPrimary
        titleLabel.numberOfLines = 2

        let excerptLabel = UILabel()
        excerptLabel.text = memory.displayExcerpt
        excerptLabel.font = UIFont(name: "Manrope-Regular", size: 13) ?? .systemFont(ofSize: 13)
        excerptLabel.textColor = KeyboardColors.textSecondary
        excerptLabel.numberOfLines = 4

        let insertBtn = makeButton(title: "Insert", primary: true)
        insertBtn.addAction(UIAction { [weak self] _ in
            self?.onInsert?()
            self?.removeFromSuperview()
        }, for: .touchUpInside)

        let copyBtn = makeButton(title: "Copy", primary: false)
        copyBtn.addAction(UIAction { [weak self] _ in
            self?.onCopy?()
            self?.removeFromSuperview()
        }, for: .touchUpInside)

        let backBtn = makeButton(title: "Back", primary: false)
        backBtn.setTitleColor(KeyboardColors.textMuted, for: .normal)
        backBtn.addAction(UIAction { [weak self] _ in
            self?.onBack?()
        }, for: .touchUpInside)

        let btnStack = UIStackView(arrangedSubviews: [backBtn, copyBtn, insertBtn])
        btnStack.axis = .horizontal
        btnStack.spacing = 8
        btnStack.distribution = .fillEqually

        let mainStack = UIStackView(arrangedSubviews: [titleLabel, excerptLabel, btnStack])
        mainStack.axis = .vertical
        mainStack.spacing = 10
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(mainStack)

        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            mainStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            btnStack.heightAnchor.constraint(equalToConstant: 36),
        ])
    }

    private func makeButton(title: String, primary: Bool) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = UIFont(name: "Manrope-SemiBold", size: 13) ?? .systemFont(ofSize: 13, weight: .semibold)
        btn.layer.cornerRadius = 10
        if primary {
            btn.backgroundColor = KeyboardColors.primary
            btn.setTitleColor(.white, for: .normal)
        } else {
            btn.backgroundColor = KeyboardColors.keyBackground
            btn.setTitleColor(KeyboardColors.textPrimary, for: .normal)
        }
        return btn
    }
}
