import UIKit

final class RecentView: UIView, UITableViewDataSource, UITableViewDelegate {

    private weak var controller: KeyboardViewController?
    private let repository: KeyboardMemoryRepository

    private let headerLabel = UILabel()
    private let backButton = UIButton(type: .system)
    private let tableView = UITableView()
    private let emptyLabel = UILabel()
    private let firstRunView = FirstRunView()

    private var memories: [KeyboardMemory] = []

    init(controller: KeyboardViewController?, repository: KeyboardMemoryRepository) {
        self.controller = controller
        self.repository = repository
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundColor = KeyboardColors.surfacePanel

        backButton.setTitle("←", for: .normal)
        backButton.titleLabel?.font = .systemFont(ofSize: 20)
        backButton.setTitleColor(KeyboardColors.primary, for: .normal)
        backButton.addAction(UIAction { [weak self] _ in
            self?.controller?.switchToKeyboard()
        }, for: .touchUpInside)

        headerLabel.text = "Recent Memories"
        headerLabel.font = UIFont(name: "Manrope-SemiBold", size: 15) ?? .systemFont(ofSize: 15, weight: .semibold)
        headerLabel.textColor = KeyboardColors.textPrimary

        let headerStack = UIStackView(arrangedSubviews: [backButton, headerLabel])
        headerStack.axis = .horizontal
        headerStack.spacing = 8
        headerStack.alignment = .center
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerStack)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.register(MemoryCell.self, forCellReuseIdentifier: "cell")
        tableView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tableView)

        emptyLabel.text = "Nothing captured yet."
        emptyLabel.font = UIFont(name: "Manrope-Medium", size: 14) ?? .systemFont(ofSize: 14, weight: .medium)
        emptyLabel.textColor = KeyboardColors.textMuted
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)

        firstRunView.translatesAutoresizingMaskIntoConstraints = false
        firstRunView.isHidden = true
        firstRunView.onOpenApp = { [weak self] in
            self?.controller?.openNeuroline()
        }
        addSubview(firstRunView)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            headerStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            headerStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),

            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),

            firstRunView.topAnchor.constraint(equalTo: topAnchor),
            firstRunView.leadingAnchor.constraint(equalTo: leadingAnchor),
            firstRunView.trailingAnchor.constraint(equalTo: trailingAnchor),
            firstRunView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    func didAppear() {
        if !SharedContainer.indexExists {
            firstRunView.isHidden = false
            tableView.isHidden = true
            return
        }
        firstRunView.isHidden = true
        tableView.isHidden = false
        memories = repository.recentMemories(limit: 10)
        emptyLabel.isHidden = !memories.isEmpty
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { memories.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath) as! MemoryCell
        cell.configure(with: memories[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let memory = memories[indexPath.row]
        controller?.insertTextAction(memory.text)
    }
}
