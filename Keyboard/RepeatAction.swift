import KeyboardCore
import UIKit

/// A button action that fires on lift, or repeats while held, using the delete repeat settings.
@MainActor
final class RepeatAction {
    var policy = TouchPolicy(TypingSettings())
    var fire: () -> Void

    private let hold = HoldTimer()
    private var didRepeat = false

    init(fire: @escaping () -> Void) { self.fire = fire }

    func down() {
        didRepeat = false
        if policy.typesOnTouch {
            fire()
            hold.once(after: policy.deleteRepeatDelay) { [weak self] in self?.startRepeat() }
        } else {
            hold.once(after: policy.deleteHoldDelay) { [weak self] in self?.startRepeat() }
        }
    }

    func up(inside: Bool) {
        hold.cancel()
        if !policy.typesOnTouch, !didRepeat, inside { fire() }
        didRepeat = false
    }

    func cancel() {
        hold.cancel()
        didRepeat = false
    }

    func attach(to button: UIControl) {
        button.addAction(UIAction { [weak self] _ in self?.down() }, for: .touchDown)
        button.addAction(UIAction { [weak self] _ in self?.up(inside: true) }, for: .touchUpInside)
        for event in [UIControl.Event.touchUpOutside, .touchCancel] {
            button.addAction(UIAction { [weak self] _ in self?.up(inside: false) }, for: event)
        }
    }

    private func startRepeat() {
        didRepeat = true
        fire()
        hold.every(policy.deleteRepeatInterval) { [weak self] in self?.fire() }
    }
}
