import KeyboardCore
import KeyboardUI
import UIKit

/// A large copy of the pressed key. It never takes touches and never animates.
@MainActor
final class KeyPopupView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        isHidden = true
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.4
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(text: String, style: ResolvedKeyStyle, keyFrame: CGRect, in bounds: CGRect, over background: RGBAColor) {
        let target = PopupRules.frame(for: keyFrame, in: bounds)
        frame = target
        backgroundColor = UIColor(style.background.composited(over: background))
        layer.cornerRadius = style.cornerRadius
        layer.borderWidth = max(style.borderWidth, 2)
        layer.borderColor = UIColor(style.border).cgColor
        label.text = text
        label.textColor = UIColor(style.text)
        label.font = .systemFont(ofSize: target.height * 0.6 * style.fontScale, weight: style.fontWeight.uiWeight)
        label.frame = bounds.isEmpty ? .zero : CGRect(origin: .zero, size: target.size).insetBy(dx: 4, dy: 4)
        isHidden = false
    }

    func hide() { isHidden = true }
}
