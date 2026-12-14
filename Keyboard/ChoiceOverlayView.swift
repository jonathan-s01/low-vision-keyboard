import KeyboardCore
import KeyboardUI
import UIKit

/// Large choices that cover the keys: accents and skin tones. The last button cancels.
@MainActor
final class ChoiceOverlayView: UIView {
    var onSelect: ((Int) -> Void)?
    var onDismiss: (() -> Void)?

    private var buttons: [KeyButton] = []
    private var fontSize: CGFloat = 40

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isShowing: Bool { !isHidden }

    func show(choices: [String], names: [String], theme: Theme, fontSize: CGFloat) {
        buttons.forEach { $0.removeFromSuperview() }
        self.fontSize = fontSize
        backgroundColor = UIColor(theme.keyboardBackground).withAlphaComponent(0.96)
        let all = choices + ["✕"]
        let spoken = names + ["cancel"]
        buttons = all.enumerated().map { index, title in
            let button = KeyButton(title: title, spoken: spoken[index])
            button.fontSize = fontSize
            button.apply(theme.base, over: theme.keyboardBackground)
            button.addAction(UIAction { [weak self] _ in self?.choose(index) }, for: .touchUpInside)
            addSubview(button)
            return button
        }
        isHidden = false
        setNeedsLayout()
        layoutIfNeeded()
        UIAccessibility.post(notification: .layoutChanged, argument: buttons.first)
    }

    func hide() {
        isHidden = true
        buttons.forEach { $0.removeFromSuperview() }
        buttons = []
    }

    /// The button under a point, in this view's coordinates. The last one is cancel.
    func index(at point: CGPoint) -> Int? {
        buttons.firstIndex { $0.frame.contains(point) }
    }

    func highlight(at point: CGPoint) {
        let hit = index(at: point)
        for (index, button) in buttons.enumerated() { button.isEmphasised = index == hit }
    }

    func choose(_ index: Int) {
        if index < buttons.count - 1 { onSelect?(index) } else { onDismiss?() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let frames = ChoiceLayout.frames(count: buttons.count, in: bounds.size)
        for (button, frame) in zip(buttons, frames) { button.frame = frame }
        accessibilityViewIsModal = true
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        onDismiss?()
    }
}
