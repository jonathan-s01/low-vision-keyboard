import KeyboardCore
import KeyboardUI
import UIKit

/// A large themed button for the strip, pages and choice overlay.
@MainActor
final class KeyButton: UIControl {
    let label = UILabel()
    private let symbolView = UIImageView()
    /// An SF Symbol drawn instead of the title, at `fontSize` points. The title is still its spoken name.
    var symbolName: String? {
        didSet {
            guard oldValue != symbolName else { return }
            symbolView.image = symbolName.flatMap { UIImage(systemName: $0) }
            label.isHidden = symbolName != nil
            symbolView.isHidden = symbolName == nil
            restyle()
        }
    }
    var fontSize: CGFloat = 28 { didSet { restyle() } }
    /// Draws the title in another typeface. Given the point size, it returns the font. Nil is the system font.
    var fontOverride: ((CGFloat) -> UIFont)? { didSet { restyle() } }
    /// Lets a title use two lines, for narrow buttons such as the column above delete.
    var allowsTwoLines = false { didSet { label.numberOfLines = allowsTwoLines ? 2 : 1 } }
    /// Draws with the colours swapped, like a pressed key.
    var isEmphasised = false { didSet { restyle() } }

    private var style: ResolvedKeyStyle?
    private var keyboardBackground = RGBAColor.black

    init(title: String, spoken: String? = nil) {
        super.init(frame: .zero)
        label.text = title
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.4
        label.isUserInteractionEnabled = false
        addSubview(label)
        symbolView.contentMode = .center
        symbolView.isHidden = true
        symbolView.isUserInteractionEnabled = false
        symbolView.isAccessibilityElement = false
        addSubview(symbolView)
        isAccessibilityElement = true
        accessibilityLabel = spoken ?? title
        accessibilityTraits = .keyboardKey
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var title: String {
        get { label.text ?? "" }
        set { label.text = newValue }
    }

    func apply(_ style: ResolvedKeyStyle, over background: RGBAColor) {
        self.style = style
        keyboardBackground = background
        restyle()
    }

    override var isHighlighted: Bool { didSet { restyle() } }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 6, dy: 2)
        symbolView.frame = bounds
    }

    private func restyle() {
        guard var style else { return }
        if isHighlighted || isEmphasised { style = style.pressed(over: keyboardBackground) }
        backgroundColor = UIColor(style.background)
        layer.cornerRadius = style.cornerRadius
        layer.borderWidth = style.borderWidth
        layer.borderColor = UIColor(style.border).cgColor
        symbolView.tintColor = UIColor(style.text)
        symbolView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(
            pointSize: fontSize, weight: style.fontWeight.symbolWeightForButtons)
        label.textColor = UIColor(style.text)
        label.font = fontOverride?(fontSize)
            ?? .systemFont(ofSize: fontSize * style.fontScale, weight: style.fontWeight.uiWeight)
    }
}

extension KeyFontWeight {
    /// Symbols follow the key's weight, so an arrow looks as heavy as the letters.
    var symbolWeightForButtons: UIImage.SymbolWeight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        }
    }
}
