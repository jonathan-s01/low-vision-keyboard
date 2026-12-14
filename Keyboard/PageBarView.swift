import KeyboardCore
import KeyboardUI
import UIKit

/// Back to letters, delete and next keyboard, for the emoji and saved text pages.
@MainActor
final class PageBarView: UIView {
    let backButton = KeyButton(title: "ABC", spoken: "letters")
    let deleteButton = KeyButton(title: "⌫", spoken: "delete")
    let nextKeyboardButton = KeyButton(title: "🌐", spoken: "next keyboard")

    var onBack: (() -> Void)?
    var onDelete: (() -> Void)?
    var policy = TouchPolicy(TypingSettings()) { didSet { deleteRepeat.policy = policy } }
    var showsNextKeyboard = true {
        didSet {
            nextKeyboardButton.isHidden = !showsNextKeyboard
            setNeedsLayout()
        }
    }

    private lazy var deleteRepeat = RepeatAction { [weak self] in self?.onDelete?() }

    override init(frame: CGRect) {
        super.init(frame: frame)
        [backButton, nextKeyboardButton, deleteButton].forEach(addSubview)
        backButton.addAction(UIAction { [weak self] _ in
            if self?.policy.typesOnTouch == true { self?.onBack?() }
        }, for: .touchDown)
        backButton.addAction(UIAction { [weak self] _ in
            if self?.policy.typesOnTouch == false { self?.onBack?() }
        }, for: .touchUpInside)
        deleteRepeat.attach(to: deleteButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func apply(theme: Theme) {
        backgroundColor = .clear
        backButton.apply(theme.style(forKeyID: "page.letters"), over: theme.keyboardBackground)
        deleteButton.apply(theme.style(forKeyID: "backspace"), over: theme.keyboardBackground)
        nextKeyboardButton.apply(theme.style(forKeyID: "nextKeyboard"), over: theme.keyboardBackground)
    }

    func cancelTimers() { deleteRepeat.cancel() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 6
        let height = max(bounds.height - gap, 0)
        let weights: [(KeyButton, CGFloat)] = [(backButton, 2), (nextKeyboardButton, 1), (deleteButton, 2)]
            .filter { !$0.0.isHidden }
        let total = weights.reduce(0) { $0 + $1.1 }
        let usable = bounds.width - gap * CGFloat(weights.count + 1)
        var x = gap
        for (button, weight) in weights {
            let width = usable * weight / total
            button.frame = CGRect(x: x, y: gap / 2, width: width, height: height)
            button.fontSize = max(height * 0.45, 18)
            x += width + gap
        }
    }
}
