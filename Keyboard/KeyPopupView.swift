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

    /// `keyFrame` and `bounds` are in this view's superview's space.
    func show(text: String, style: ResolvedKeyStyle, keyFrame: CGRect, in bounds: CGRect,
              over background: RGBAColor, size: KeyPopupSize) {
        let target = PopupRules.frame(for: keyFrame, in: bounds, size: size,
                                      scale: CGFloat(style.effectiveBubbleScale))
        frame = target
        backgroundColor = UIColor(style.effectiveBubbleBackground.composited(over: background))
        layer.cornerRadius = min(style.cornerRadius * (size == .huge ? 2 : 1), min(target.width, target.height) / 2)
        layer.borderWidth = max(style.borderWidth, 2)
        layer.borderColor = UIColor(style.effectiveBubbleBorder).cgColor
        label.text = text
        label.textColor = UIColor(style.effectiveBubbleText)
        let fontHeight = min(target.height, target.width * 1.4)
        label.font = .systemFont(ofSize: fontHeight * 0.6 * style.fontScale, weight: style.fontWeight.uiWeight)
        label.frame = CGRect(origin: .zero, size: target.size).insetBy(dx: 4, dy: 4)
        isHidden = false
    }

    func hide() { isHidden = true }
}
