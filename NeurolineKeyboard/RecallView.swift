import UIKit

final class RecallView: UIView, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {

    private weak var controller: KeyboardViewController?
    private let repository: KeyboardMemoryRepository

    private let headerLabel = UILabel()
    private let backButton = UIButton(type: .system)
    private let searchField = UITextField()
    private let tableView = UITableView()
    private let emptyLabel = UILabel()
    private let firstRunView = FirstRunView()

    private var memories: [KeyboardMemory] = []
    private var searchTimer: Timer?
    private var selectedMemory: KeyboardMemory?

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

        headerLabel.text = "Recall from Neuroline"
        headerLabel.font = UIFont(name: "Manrope-SemiBold", size: 15) ?? .systemFont(ofSize: 15, weight: .semibold)
        headerLabel.textColor = KeyboardColors.textPrimary

        let headerStack = UIStackView(arrangedSubviews: [backButton, headerLabel])
        headerStack.axis = .horizontal
        headerStack.spacing = 8
        headerStack.alignment = .center
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerStack)

        searchField.placeholder = "🔍  Search your memories..."
        searchField.font = UIFont(name: "Manrope-Regular", size: 14) ?? .systemFont(ofSize: 14)
        searchField.backgroundColor = KeyboardColors.keyBackground
        searchField.layer.cornerRadius = 10
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        searchField.leftViewMode = .always
        searchField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        searchField.rightViewMode = .always
        searchField.delegate = self
        searchField.autocorrectionType = .no
        searchField.returnKeyType = .search
        searchField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(searchField)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.register(MemoryCell.self, forCellReuseIdentifier: "cell")
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.keyboardDismissMode = .none
        addSubview(tableView)

        emptyLabel.text = "No matching thoughts"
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

            searchField.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 6),
            searchField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            searchField.heightAnchor.constraint(equalToConstant: 34),

            tableView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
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
            searchField.isHidden = true
            return
        }
        firstRunView.isHidden = true
        tableView.isHidden = false
        searchField.isHidden = false
        performSearch("")
    }

    private func performSearch(_ query: String) {
        memories = repository.searchMemories(query: query, limit: 8)
        emptyLabel.isHidden = !memories.isEmpty
        tableView.reloadData()
    }

    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        searchTimer?.invalidate()
        searchTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false) { [weak self] _ in
            self?.performSearch(textField.text ?? "")
        }
        return true
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        performSearch(textField.text ?? "")
        return false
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
        showInsertSheet(for: memory)
    }

    private func showInsertSheet(for memory: KeyboardMemory) {
        let alert = InsertOverlay(memory: memory)
        alert.onInsert = { [weak self] in
            self?.controller?.insertTextAction(memory.text)
        }
        alert.onCopy = {
            UIPasteboard.general.string = memory.text
        }
        alert.onBack = { [weak alert] in
            alert?.removeFromSuperview()
        }
        alert.translatesAutoresizingMaskIntoConstraints = false
        addSubview(alert)
        NSLayoutConstraint.activate([
            alert.topAnchor.constraint(equalTo: topAnchor),
            alert.leadingAnchor.constraint(equalTo: leadingAnchor),
            alert.trailingAnchor.constraint(equalTo: trailingAnchor),
            alert.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }
}
