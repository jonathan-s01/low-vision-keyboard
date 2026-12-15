import KeyboardCore
import KeyboardUI
import UIKit

/// Back to letters, delete and next keyboard, for the emoji, saved text and More pages.
///
/// The bar covers the whole page but passes touches through everywhere except its buttons. Back and
/// next keyboard sit in a strip along the bottom. Delete sits at `deleteFrame`, the place and size of
/// the letters page's delete key, so muscle memory works. Without a frame it joins the bottom strip.
@MainActor
final class PageBarView: UIView {
    let backButton = KeyButton(title: "ABC", spoken: "letters")
    let deleteButton = KeyButton(title: "⌫", spoken: "delete")
    let nextKeyboardButton = KeyButton(title: "🌐", spoken: "next keyboard")

    var onBack: (() -> Void)?
    var onDelete: (() -> Void)?
    var onRepeatDelete: ((RepeatTick) -> Void)?
    var policy = TouchPolicy(TypingSettings()) { didSet { deleteRepeat.policy = policy } }
    var showsNextKeyboard = true {
        didSet {
            nextKeyboardButton.isHidden = !showsNextKeyboard
            setNeedsLayout()
        }
    }

    /// In the page's coordinates, which are the bar's own.
    var deleteFrame: CGRect? {
        didSet { if oldValue != deleteFrame { setNeedsLayout() } }
    }

    private lazy var deleteRepeat = RepeatAction(usesWords: true, onTap: { [weak self] in self?.onDelete?() },
                                                 onRepeat: { [weak self] in self?.onRepeatDelete?($0) })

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

    func stopRepeating() { deleteRepeat.stopRepeating() }

    /// Only the buttons take touches, so the page underneath stays usable.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 6
        let stripHeight = KeyboardSizing.barHeight(content: bounds.height)
        let strip = CGRect(x: 0, y: bounds.height - stripHeight, width: bounds.width, height: stripHeight)
        let height = max(strip.height - gap, 0)
        var stripButtons: [(KeyButton, CGFloat)] = [(backButton, 2), (nextKeyboardButton, 1)]
        var stripWidth = bounds.width
        if let delete = deleteFrame {
            deleteButton.frame = delete
            deleteButton.fontSize = max(min(delete.height * 0.62, delete.width * 0.85), 18)
            // If the delete key reaches down into the strip, the strip stops short of it.
            if delete.maxY + gap > strip.minY { stripWidth = max(delete.minX - gap / 2, 0) }
        } else {
            stripButtons.append((deleteButton, 2))
        }
        let weights = stripButtons.filter { !$0.0.isHidden }
        let total = weights.reduce(0) { $0 + $1.1 }
        let usable = stripWidth - gap * CGFloat(weights.count + 1)
        var x = gap
        for (button, weight) in weights {
            let width = usable * weight / max(total, 1)
            button.frame = CGRect(x: x, y: strip.minY + gap / 2, width: width, height: height)
            button.fontSize = max(height * 0.45, 18)
            x += width + gap
        }
    }
}
