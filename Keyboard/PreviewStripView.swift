import KeyboardCore
import KeyboardUI
import UIKit

/// The strip at the top: the key under the finger, the current word and swipe alternatives.
@MainActor
final class PreviewStripView: UIView {
    var onButton: ((Int) -> Void)?
    var onSuggestion: ((Int) -> Void)?

    private let keyBox = UILabel()
    private let wordLabel = UILabel()
    private var buttons: [KeyButton] = []
    private var theme = Theme.starters[0]
    private var hint = ""
    private var suggestionButtons: [KeyButton] = []
    private var suggestionWords: [String] = []
    private var suggestionOptions = SuggestionSettings()
    private var directTouch = false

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

    /// The look of the suggestion buttons. Does nothing when suggestions are off, which is how it always was.
    func apply(suggestions options: SuggestionSettings) {
        let clamped = options.clamped
        suggestionOptions = clamped
        guard clamped.enabled else {
            suggestionButtons.forEach { $0.removeFromSuperview() }
            suggestionButtons = []
            suggestionWords = []
            return
        }
        if suggestionButtons.count != clamped.count {
            suggestionButtons.forEach { $0.removeFromSuperview() }
            suggestionButtons = (0..<clamped.count).map { index in
                let button = KeyButton(title: "")
                button.accessibilityTraits = .button
                button.label.minimumScaleFactor = 0.2
                button.addAction(UIAction { [weak self] _ in self?.onSuggestion?(index) }, for: .touchUpInside)
                addSubview(button)
                return button
            }
        }
        var style = theme.base
        if let color = clamped.textColor { style.text = color }
        if let color = clamped.backgroundColor { style.background = color }
        let weight: UIFont.Weight = clamped.usesBold(systemBoldText: UIAccessibility.isBoldTextEnabled) ? .bold : .regular
        let design = clamped.font
        for button in suggestionButtons {
            button.apply(style, over: theme.keyboardBackground)
            button.fontOverride = { size in design.uiFont(size: size, weight: weight) }
        }
        showSuggestions()
        setNeedsLayout()
    }

    func setDirectTouch(_ on: Bool) {
        directTouch = on
        for button in suggestionButtons {
            if on { button.accessibilityTraits.insert(.allowsDirectInteraction) }
            else { button.accessibilityTraits.remove(.allowsDirectInteraction) }
        }
    }

    /// Words to tap. Swipe alternatives and the restore button take the room first.
    func setSuggestions(_ words: [String]) {
        guard words != suggestionWords else { return }
        suggestionWords = words
        showSuggestions()
        setNeedsLayout()
    }

    private func showSuggestions() {
        for (index, button) in suggestionButtons.enumerated() {
            let word = suggestionWords.indices.contains(index) ? suggestionWords[index] : nil
            button.isHidden = word == nil || !buttons.isEmpty
            if let word {
                button.title = word
                button.accessibilityLabel = "Suggestion: \(word)"
                button.accessibilityHint = "Types the word and a space"
            }
        }
        setDirectTouch(directTouch)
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
        defer { showSuggestions() }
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
        if buttons.isEmpty, !suggestionButtons.isEmpty {
            let available = bounds.width - height - gap * 3
            let count = CGFloat(suggestionButtons.count)
            let width = (available * 0.72 - gap * (count - 1)) / count
            let buttonHeight = max(height, min(44, bounds.height))
            let size = CGFloat(suggestionOptions.fontSize(buttonHeight: Double(buttonHeight)))
            var x = right - width * count - gap * (count - 1)
            for button in suggestionButtons {
                button.fontSize = size
                button.frame = CGRect(x: x, y: (bounds.height - buttonHeight) / 2, width: width, height: buttonHeight)
                x += width + gap
            }
            right -= width * count + gap * count
        }
        let left = keyBox.frame.maxX + gap
        wordLabel.frame = CGRect(x: left, y: 0, width: max(right - left, 0), height: bounds.height)
        accessibilityElements = [wordLabel] + buttons + suggestionButtons.filter { !$0.isHidden }
    }
}

extension SuggestionFont {
    func uiFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign
        switch self {
        case .system: return base
        case .rounded: design = .rounded
        case .serif: design = .serif
        case .monospaced: design = .monospaced
        }
        return base.fontDescriptor.withDesign(design).map { UIFont(descriptor: $0, size: size) } ?? base
    }
}
