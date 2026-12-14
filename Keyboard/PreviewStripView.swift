import KeyboardCore
import KeyboardUI
import UIKit

/// The strip at the top: the key under the finger, the current word and swipe alternatives.
@MainActor
final class PreviewStripView: UIView {
    var onButton: ((Int) -> Void)?

    private let keyBox = UILabel()
    private let wordLabel = UILabel()
    private var buttons: [KeyButton] = []
    private var theme = Theme.starters[0]
    private var hint = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        keyBox.textAlignment = .center
        keyBox.adjustsFontSizeToFitWidth = true
        keyBox.minimumScaleFactor = 0.4
        keyBox.layer.masksToBounds = true
        keyBox.isAccessibilityElement = false
        wordLabel.adjustsFontSizeToFitWidth = true
        wordLabel.minimumScaleFactor = 0.4
        wordLabel.lineBreakMode = .byTruncatingHead
        wordLabel.isAccessibilityElement = true
        wordLabel.accessibilityLabel = "Current word"
        addSubview(keyBox)
        addSubview(wordLabel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func apply(theme: Theme) {
        self.theme = theme
        let style = theme.base
        backgroundColor = UIColor(theme.keyboardBackground)
        wordLabel.textColor = UIColor(style.text)
        keyBox.backgroundColor = UIColor(style.background)
        keyBox.textColor = UIColor(style.text)
        keyBox.layer.borderColor = UIColor(style.border).cgColor
        keyBox.layer.borderWidth = style.borderWidth
        keyBox.layer.cornerRadius = style.cornerRadius
        keyBox.font = .systemFont(ofSize: 30, weight: style.fontWeight.uiWeight)
        wordLabel.font = .systemFont(ofSize: 30, weight: style.fontWeight.uiWeight)
        for button in buttons { button.apply(style, over: theme.keyboardBackground) }
        setNeedsLayout()
    }

    func setKey(_ text: String?) {
        keyBox.text = text
        keyBox.alpha = text == nil ? 0 : 1
    }

    func setWord(_ word: String) {
        wordLabel.text = word
        wordLabel.accessibilityValue = word
    }

    /// Large buttons beside the word: swipe alternatives, or the original word after a correction.
    func setButtons(_ words: [String], hint newHint: String) {
        guard words != buttons.map(\.title) || newHint != hint else { return }
        hint = newHint
        buttons.forEach { $0.removeFromSuperview() }
        buttons = words.enumerated().map { index, word in
            let button = KeyButton(title: word)
            button.accessibilityHint = newHint
            button.apply(theme.base, over: theme.keyboardBackground)
            button.addAction(UIAction { [weak self] _ in self?.onButton?(index) }, for: .touchUpInside)
            addSubview(button)
            return button
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 6
        let height = bounds.height - gap
        guard height > 0 else { return }
        let fontSize = max(min(height * 0.62, 44), 18)
        wordLabel.font = .systemFont(ofSize: fontSize, weight: theme.base.fontWeight.uiWeight)
        keyBox.font = .systemFont(ofSize: fontSize, weight: theme.base.fontWeight.uiWeight)
        keyBox.frame = CGRect(x: gap, y: gap / 2, width: height, height: height)
        var right = bounds.width - gap
        if !buttons.isEmpty {
            let available = bounds.width - height - gap * 3
            let count = CGFloat(buttons.count)
            let width = min((available * 0.7 - gap * (count - 1)) / count, available * 0.4)
            for button in buttons.reversed() {
                button.fontSize = fontSize
                button.frame = CGRect(x: right - width, y: gap / 2, width: width, height: height)
                right -= width + gap
            }
        }
        let left = keyBox.frame.maxX + gap
        wordLabel.frame = CGRect(x: left, y: 0, width: max(right - left, 0), height: bounds.height)
        accessibilityElements = [wordLabel] + buttons
    }
}
