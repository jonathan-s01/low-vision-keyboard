import KeyboardCore
import KeyboardUI
import UIKit

/// A large themed button for the strip, pages and choice overlay.
@MainActor
final class KeyButton: UIControl {
    let label = UILabel()
    var fontSize: CGFloat = 28 { didSet { restyle() } }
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
    }

    private func restyle() {
        guard var style else { return }
        if isHighlighted || isEmphasised { style = style.pressed(over: keyboardBackground) }
        backgroundColor = UIColor(style.background)
        layer.cornerRadius = style.cornerRadius
        layer.borderWidth = style.borderWidth
        layer.borderColor = UIColor(style.border).cgColor
        label.textColor = UIColor(style.text)
        label.font = .systemFont(ofSize: fontSize * style.fontScale, weight: style.fontWeight.uiWeight)
    }
}
