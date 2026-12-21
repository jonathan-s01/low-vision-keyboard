import KeyboardCore
import KeyboardUI
import UIKit

@MainActor
final class EmojiCell: UICollectionViewCell {
    static let identifier = "emoji"
    let label = UILabel()
    private var normal = UIColor.clear
    private var pressed = UIColor.clear

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        contentView.addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ item: EmojiItem, size: CGFloat, style: ResolvedKeyStyle, background: RGBAColor) {
        label.text = item.text
        label.font = .systemFont(ofSize: size)
        accessibilityLabel = item.name
        normal = UIColor(style.background)
        pressed = UIColor(style.pressed(over: background).background)
        contentView.backgroundColor = normal
        contentView.layer.cornerRadius = style.cornerRadius
        contentView.layer.borderWidth = style.borderWidth
        contentView.layer.borderColor = UIColor(style.border).cgColor
    }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? pressed : normal }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds.insetBy(dx: 2, dy: 2)
    }
}

/// A section heading. Each section has its own reuse identifier (`identifier(for:)`), so the view is never
/// recycled for a different section. Its accessibility label always comes from the title it shows, so
/// VoiceOver can't read a stale one when it jumps by heading. It is the only heading: the category bar's
/// buttons are keys, not headings.
@MainActor
final class EmojiHeader: UICollectionReusableView {
    static func identifier(for section: Int) -> String { "header.\(section)" }
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .header
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The heading's own style: text colour, weight and size, and a fill, border and corners if a theme sets them.
    func configure(title: String, style: ResolvedKeyStyle) {
        label.text = title
        label.textColor = UIColor(style.text)
        label.font = .systemFont(ofSize: 22 * style.fontScale, weight: style.fontWeight.uiWeight)
        backgroundColor = UIColor(style.background)
        layer.cornerRadius = style.cornerRadius
        layer.borderWidth = style.borderWidth
        layer.borderColor = UIColor(style.border).cgColor
    }

    override var accessibilityLabel: String? {
        get { label.text }
        set {}
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        label.text = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 8, dy: 0)
    }
}

/// The category bar: a strip that scrolls sideways and never up or down. Without the lock the bar could
/// be dragged a little upwards (extra room from the safe area, or a slanted drag), which moved every
/// symbol out of its clipped frame, and they couldn't be used again.
@MainActor
final class CategoryBarView: UIScrollView {
    private var buttons: [KeyButton] = []
    private let gap: CGFloat = 6

    override init(frame: CGRect) {
        super.init(frame: frame)
        removeSystemScrollChrome()
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        alwaysBounceVertical = false
        alwaysBounceHorizontal = false
        isDirectionalLockEnabled = true
        bounces = false
        delaysContentTouches = false
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Whatever sets the offset, it never has a vertical part and never leaves the content.
    override var contentOffset: CGPoint {
        get { super.contentOffset }
        set { super.contentOffset = CategoryBarMath.clamped(newValue, content: contentSize, bounds: bounds.size) }
    }

    func setButtons(_ new: [KeyButton]) {
        buttons.forEach { $0.removeFromSuperview() }
        buttons = new
        new.forEach(addSubview)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = EmojiPageLayout.categoryButtonWidth(rowHeight: bounds.height)
        let frames = CategoryBarMath.buttonFrames(count: buttons.count, buttonWidth: width, gap: gap, height: bounds.height)
        for (button, frame) in zip(buttons, frames) {
            button.frame = frame
            button.fontSize = max(min(bounds.height * 0.55, 30), 18)
        }
        contentSize = CategoryBarMath.contentSize(count: buttons.count, buttonWidth: width, gap: gap, height: bounds.height)
        contentOffset = contentOffset
    }

    /// A drag that starts on a button still scrolls the bar.
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}
