import UIKit

final class StandardKeyboardView: UIView {

    private weak var controller: KeyboardViewController?
    private var deleteRepeatTimer: Timer?

    private enum KeyboardState {
        case lower, upper, numbers, symbols
    }

    private var state: KeyboardState = .lower {
        didSet { rebuildKeys() }
    }

    private let rowsStack = UIStackView()
    private let keySpacing: CGFloat = 6
    private let rowSpacing: CGFloat = 10

    private let lowerRows: [[String]] = [
        ["q","w","e","r","t","y","u","i","o","p"],
        ["a","s","d","f","g","h","j","k","l"],
        ["⇧","z","x","c","v","b","n","m","⌫"],
        ["🌐","123"," ","return"],
    ]
    private let upperRows: [[String]] = [
        ["Q","W","E","R","T","Y","U","I","O","P"],
        ["A","S","D","F","G","H","J","K","L"],
        ["⇧","Z","X","C","V","B","N","M","⌫"],
        ["🌐","ABC"," ","return"],
    ]
    private let numberRows: [[String]] = [
        ["1","2","3","4","5","6","7","8","9","0"],
        ["-","/",":",";","(",")","$","&","@","\""],
        ["#+=",".",",","?","!","'","⌫"],
        ["🌐","ABC"," ","return"],
    ]
    private let symbolRows: [[String]] = [
        ["[","]","{","}","#","%","^","*","+","="],
        ["_","\\","|","~","<",">","€","£","¥","•"],
        ["123",".",",","?","!","'","⌫"],
        ["🌐","ABC"," ","return"],
    ]

    init(controller: KeyboardViewController?) {
        self.controller = controller
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit {
        deleteRepeatTimer?.invalidate()
    }

    private func setup() {
        rowsStack.axis = .vertical
        rowsStack.spacing = rowSpacing
        rowsStack.alignment = .fill
        rowsStack.distribution = .fillEqually
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rowsStack)

        NSLayoutConstraint.activate([
            rowsStack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            rowsStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            rowsStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
            rowsStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])

        rebuildKeys()
    }

    private func rebuildKeys() {
        stopDeleteRepeat()
        rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let rows: [[String]]
        switch state {
        case .lower: rows = lowerRows
        case .upper: rows = upperRows
        case .numbers: rows = numberRows
        case .symbols: rows = symbolRows
        }

        for row in rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.spacing = keySpacing
            rowStack.alignment = .fill
            rowStack.distribution = .fillEqually

            for key in row {
                let btn = makeKey(key)
                if key == " " {
                    btn.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
                    rowStack.distribution = .fill
                }
                rowStack.addArrangedSubview(btn)
            }
            rowsStack.addArrangedSubview(rowStack)
        }
    }

    private func makeKey(_ key: String) -> KeyboardKeyButton {
        let btn = KeyboardKeyButton(type: .custom)
        btn.keyValue = key
        btn.layer.cornerRadius = 5
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 1)
        btn.layer.shadowOpacity = 0.18
        btn.layer.shadowRadius = 0.4
        btn.clipsToBounds = false
        btn.isExclusiveTouch = true
        btn.adjustsImageWhenHighlighted = false

        let isSpecial = ["⇧", "⌫", "123", "ABC", "#+=", "🌐", "return"].contains(key)
        if isSpecial {
            btn.normalBackground = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.18, green: 0.18, blue: 0.20, alpha: 1)
                    : UIColor(red: 0.68, green: 0.70, blue: 0.73, alpha: 1)
            }
            btn.pressedBackground = KeyboardColors.keyBackground
        } else {
            btn.normalBackground = KeyboardColors.keyBackground
            btn.pressedBackground = KeyboardColors.keyPressedBackground
        }
        btn.backgroundColor = btn.normalBackground

        if key == " " {
            btn.setTitle("space", for: .normal)
        } else if key == "return" {
            btn.setTitle("return", for: .normal)
        } else {
            btn.setTitle(key, for: .normal)
        }

        btn.setTitleColor(KeyboardColors.keyText, for: .normal)
        btn.setTitleColor(KeyboardColors.keyText, for: .highlighted)
        btn.tintColor = KeyboardColors.keyText
        applyGlyph(key, to: btn)

        if key == "⌫" {
            btn.addTarget(self, action: #selector(deleteTouchDown(_:)), for: .touchDown)
            btn.addTarget(self, action: #selector(deleteTouchEnded(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        } else if isLayoutModifier(key) {
            btn.addTarget(self, action: #selector(modifierTouchDown(_:)), for: .touchDown)
            btn.addTarget(self, action: #selector(modifierTouchUp(_:)), for: .touchUpInside)
        } else {
            btn.addTarget(self, action: #selector(characterTouchDown(_:)), for: .touchDown)
            btn.addTarget(self, action: #selector(characterTouchUp(_:)), for: .touchUpInside)
        }

        return btn
    }

    private func applyGlyph(_ key: String, to btn: KeyboardKeyButton) {
        let letterFont = UIFont.systemFont(ofSize: 25, weight: .regular)
        let functionFont = UIFont.systemFont(ofSize: 16, weight: .regular)
        let symbol = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)

        btn.setImage(nil, for: .normal)
        switch key {
        case "⇧":
            btn.setTitle(nil, for: .normal)
            let name = state == .upper ? "shift.fill" : "shift"
            btn.setImage(UIImage(systemName: name, withConfiguration: symbol), for: .normal)
        case "⌫":
            btn.setTitle(nil, for: .normal)
            btn.setImage(UIImage(systemName: "delete.backward", withConfiguration: symbol), for: .normal)
        case "🌐":
            btn.setTitle(nil, for: .normal)
            btn.setImage(UIImage(systemName: "globe", withConfiguration: symbol), for: .normal)
        case " ", "return", "123", "ABC", "#+=":
            btn.titleLabel?.font = functionFont
        default:
            btn.titleLabel?.font = letterFont
        }
        btn.titleLabel?.adjustsFontSizeToFitWidth = true
        btn.titleLabel?.minimumScaleFactor = 0.75
    }

    private func isLayoutModifier(_ key: String) -> Bool {
        ["⇧", "123", "ABC", "#+=", "🌐"].contains(key)
    }

    @objc private func characterTouchDown(_ sender: KeyboardKeyButton) {
        controller?.playKeyClick()
        switch sender.keyValue {
        case "return":
            controller?.insertTextAction("\n")
        case " ":
            controller?.insertTextAction(" ")
        default:
            controller?.insertTextAction(sender.keyValue)
        }
    }

    @objc private func characterTouchUp(_ sender: KeyboardKeyButton) {
        if state == .upper { state = .lower }
    }

    @objc private func modifierTouchDown(_ sender: KeyboardKeyButton) {
        controller?.playKeyClick()
    }

    @objc private func modifierTouchUp(_ sender: KeyboardKeyButton) {
        handleKey(sender.keyValue)
    }

    @objc private func deleteTouchDown(_ sender: KeyboardKeyButton) {
        controller?.playKeyClick()
        controller?.deleteBackwardAction()
        stopDeleteRepeat()
        let start = Timer(timeInterval: 0.45, repeats: false) { [weak self] _ in
            self?.controller?.playKeyClick()
            self?.controller?.deleteBackwardAction()
            let repeatTimer = Timer(timeInterval: 0.07, repeats: true) { [weak self] _ in
                self?.controller?.deleteBackwardAction()
            }
            RunLoop.main.add(repeatTimer, forMode: .common)
            self?.deleteRepeatTimer = repeatTimer
        }
        RunLoop.main.add(start, forMode: .common)
        deleteRepeatTimer = start
    }

    @objc private func deleteTouchEnded(_ sender: KeyboardKeyButton) {
        stopDeleteRepeat()
    }

    private func stopDeleteRepeat() {
        deleteRepeatTimer?.invalidate()
        deleteRepeatTimer = nil
    }

    private func handleKey(_ key: String) {
        switch key {
        case "⌫":
            controller?.deleteBackwardAction()
        case "⇧":
            state = state == .upper ? .lower : .upper
        case "123":
            state = state == .numbers ? .symbols : .numbers
        case "#+=":
            state = .symbols
        case "ABC":
            state = .lower
        case "🌐":
            controller?.nextKeyboard()
        case "return":
            controller?.insertTextAction("\n")
        case " ":
            controller?.insertTextAction(" ")
        default:
            controller?.insertTextAction(key)
            if state == .upper { state = .lower }
        }
    }
}

private final class KeyboardKeyButton: UIButton {
    var keyValue = ""
    var normalBackground: UIColor = .white
    var pressedBackground: UIColor = .gray

    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? pressedBackground : normalBackground
        }
    }
}
