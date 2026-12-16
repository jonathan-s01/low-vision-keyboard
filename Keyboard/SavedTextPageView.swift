import KeyboardCore
import KeyboardUI
import UIKit

/// Large buttons that each type a saved piece of text.
@MainActor
final class SavedTextPageView: UIView {
    var onSelect: ((SavedText) -> Void)?

    let bar = PageBarView()
    /// Where the letters page has delete, 123 and the globe. The page keeps clear of delete and the bar
    /// draws all three there.
    var keyFrames: PageKeyFrames? {
        didSet {
            guard oldValue != keyFrames else { return }
            bar.keyFrames = keyFrames
            setNeedsLayout()
        }
    }
    private var deleteFrame: CGRect? { keyFrames?.delete }
    private let scroll = UIScrollView()
    private let emptyLabel = UILabel()
    private var buttons: [KeyButton] = []
    private var theme = Theme.starters[0]

    override init(frame: CGRect) {
        super.init(frame: frame)
        emptyLabel.text = "No saved text yet. Add some in the Accessible Keyboard app."
        emptyLabel.numberOfLines = 0
        emptyLabel.textAlignment = .center
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.alwaysBounceHorizontal = false
        scroll.isDirectionalLockEnabled = true
        scroll.addSubview(emptyLabel)
        addSubview(scroll)
        addSubview(bar)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(items: [SavedText], theme: Theme) {
        self.theme = theme
        bar.apply(theme: theme)
        buttons.forEach { $0.removeFromSuperview() }
        buttons = items.map { item in
            let title = [item.emoji, item.name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
            let button = KeyButton(title: title, spoken: item.name)
            button.apply(theme.base, over: theme.keyboardBackground)
            button.accessibilityHint = "Types the saved text"
            button.addAction(UIAction { [weak self] _ in self?.onSelect?(item) }, for: .touchUpInside)
            scroll.addSubview(button)
            return button
        }
        emptyLabel.isHidden = !items.isEmpty
        emptyLabel.textColor = UIColor(theme.base.text)
        emptyLabel.font = .systemFont(ofSize: 24, weight: theme.base.fontWeight.uiWeight)
        setNeedsLayout()
    }

    func cancelTimers() { bar.cancelTimers() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let contentHeight = bar.contentHeight(pageHeight: bounds.height)
        let width = PageDeleteKey.widthBesideDelete(deleteFrame, pageWidth: bounds.width)
        scroll.frame = CGRect(x: 0, y: 0, width: width, height: contentHeight)
        bar.frame = bounds
        let gap: CGFloat = 8
        let height = max(min(scroll.bounds.height / 3, 80), 60)
        var y = gap
        for button in buttons {
            button.fontSize = height * 0.42
            button.frame = CGRect(x: gap, y: y, width: width - gap * 2, height: height)
            y += height + gap
        }
        emptyLabel.frame = scroll.bounds.insetBy(dx: 16, dy: 8)
        scroll.contentSize = CGSize(width: width, height: buttons.isEmpty ? 0 : y)
    }
}
