import KeyboardCore
import KeyboardUI
import UIKit

/// Back to letters, delete and next keyboard, for the emoji, saved text and More pages.
///
/// The bar covers the whole page but passes touches through everywhere except its buttons. Back (ABC),
/// the globe and delete sit at `keyFrames`: the place and size of the letters page's 123 key, globe and
/// delete key, so muscle memory works. Without frames they share a strip along the bottom.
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

    /// In the page's coordinates, which are the bar's own. Delete, ABC and the globe go where the
    /// letters page has its delete key, 123 key and globe.
    var keyFrames: PageKeyFrames? {
        didSet { if oldValue != keyFrames { setNeedsLayout() } }
    }

    /// The height of the page above the bottom row, where its own content goes.
    func contentHeight(pageHeight: CGFloat) -> CGFloat {
        guard let keyFrames else { return pageHeight - KeyboardSizing.barHeight(content: pageHeight) }
        return max(min(keyFrames.bottomRow.minY, pageHeight), 0)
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
        guard let frames = keyFrames else {
            layoutWithoutFrames()
            return
        }
        backButton.frame = frames.back
        backButton.fontSize = max(min(frames.back.height * 0.45, 28), 18)
        deleteButton.frame = frames.delete
        deleteButton.fontSize = max(min(frames.delete.height * 0.62, frames.delete.width * 0.85), 18)
        if let globe = frames.nextKeyboard {
            nextKeyboardButton.frame = globe
        } else {
            nextKeyboardButton.frame = CGRect(x: frames.back.maxX + 6, y: frames.back.minY,
                                              width: frames.back.width, height: frames.back.height)
        }
        nextKeyboardButton.fontSize = max(min(frames.back.height * 0.45, 28), 18)
    }

    /// Before the keyboard has a size: back, next keyboard and delete share a strip.
    private func layoutWithoutFrames() {
        let gap: CGFloat = 6
        let stripHeight = KeyboardSizing.barHeight(content: bounds.height)
        let strip = CGRect(x: 0, y: bounds.height - stripHeight, width: bounds.width, height: stripHeight)
        let height = max(strip.height - gap, 0)
        let stripButtons: [(KeyButton, CGFloat)] = [(backButton, 2), (nextKeyboardButton, 1), (deleteButton, 2)]
        let weights = stripButtons.filter { !$0.0.isHidden }
        let total = weights.reduce(0) { $0 + $1.1 }
        let usable = bounds.width - gap * CGFloat(weights.count + 1)
        var x = gap
        for (button, weight) in weights {
            let width = usable * weight / max(total, 1)
            button.frame = CGRect(x: x, y: strip.minY + gap / 2, width: width, height: height)
            button.fontSize = max(height * 0.45, 18)
            x += width + gap
        }
    }
}
