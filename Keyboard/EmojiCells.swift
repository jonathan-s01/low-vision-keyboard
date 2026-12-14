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

@MainActor
final class EmojiHeader: UICollectionReusableView {
    static let identifier = "header"
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .header
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 8, dy: 0)
    }
}
