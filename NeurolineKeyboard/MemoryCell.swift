import UIKit

final class MemoryCell: UITableViewCell {

    private let titleLabel = UILabel()
    private let timeLabel = UILabel()
    private let iconLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = .clear
        selectionStyle = .none

        let card = UIView()
        card.backgroundColor = KeyboardColors.keyBackground
        card.layer.cornerRadius = 10
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        iconLabel.font = .systemFont(ofSize: 12)
        iconLabel.setContentHuggingPriority(.required, for: .horizontal)

        titleLabel.font = UIFont(name: "Manrope-Medium", size: 14) ?? .systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = KeyboardColors.textPrimary
        titleLabel.numberOfLines = 2

        timeLabel.font = UIFont(name: "Manrope-Regular", size: 11) ?? .systemFont(ofSize: 11)
        timeLabel.textColor = KeyboardColors.textMuted
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)

        let textStack = UIStackView(arrangedSubviews: [titleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [iconLabel, textStack, timeLabel])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -2),

            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
        ])
    }

    func configure(with memory: KeyboardMemory) {
        titleLabel.text = memory.displayTitle
        timeLabel.text = memory.relativeTime
        iconLabel.text = memory.sourceIcon
    }
}
