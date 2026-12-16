import KeyboardCore
import UIKit

/// A button action that fires on lift, or repeats while held, using the delete repeat settings.
/// Delete also switches to whole words after a longer hold. Arrows keep repeating by one step.
@MainActor
final class RepeatAction {
    var policy = TouchPolicy(TypingSettings())
    private let usesWords: Bool
    private let onTap: () -> Void
    private let onRepeat: (RepeatTick) -> Void

    private let hold = HoldTimer()
    private let repeater = DeleteRepeater()
    private var didRepeat = false

    init(usesWords: Bool = false, onTap: @escaping () -> Void, onRepeat: @escaping (RepeatTick) -> Void) {
        self.usesWords = usesWords
        self.onTap = onTap
        self.onRepeat = onRepeat
    }

    func down() {
        didRepeat = false
        if policy.typesOnTouch {
            onTap()
            hold.once(after: policy.deleteRepeatDelay) { [weak self] in self?.startRepeat() }
        } else {
            hold.once(after: policy.deleteHoldDelay) { [weak self] in self?.startRepeat() }
        }
    }

    func up(inside: Bool) {
        hold.cancel()
        repeater.stop()
        if !policy.typesOnTouch, !didRepeat, inside { onTap() }
        didRepeat = false
    }

    func cancel() {
        hold.cancel()
        repeater.stop()
        didRepeat = false
    }

    /// The text ran out. Repeating stops, and letting go afterwards does nothing more.
    func stopRepeating() {
        hold.cancel()
        repeater.stop()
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
        repeater.start(policy: policy, usesWords: usesWords) { [weak self] tick in self?.onRepeat(tick) }
    }
}
