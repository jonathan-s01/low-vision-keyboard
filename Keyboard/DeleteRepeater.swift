import KeyboardCore

/// What one repeat of a held delete removes.
enum DeleteStep: Equatable {
    case character, word
}

struct RepeatTick: Equatable {
    var step: DeleteStep
    /// The first repeat of a hold.
    var isFirst: Bool
}

/// Repeats while a button is held. Letters first, then, if asked, whole words after the second
/// threshold. Words repeat at a steady, slower pace so each one can be heard and followed.
@MainActor
final class DeleteRepeater {
    private let letters = HoldTimer()
    private let words = HoldTimer()
    private(set) var isRunning = false

    func start(policy: TouchPolicy, usesWords: Bool, tick: @escaping @MainActor (RepeatTick) -> Void) {
        stop()
        isRunning = true
        tick(RepeatTick(step: .character, isFirst: true))
        // The tick may already have reached the edge of the text and stopped everything.
        guard isRunning else { return }
        letters.every(policy.deleteRepeatInterval) { tick(RepeatTick(step: .character, isFirst: false)) }
        guard usesWords else { return }
        words.once(after: policy.deleteWordsAfterRepeatStart) { [weak self] in
            guard let self, isRunning else { return }
            let interval = policy.deleteWordInterval
            tick(RepeatTick(step: .word, isFirst: false))
            guard isRunning else { return }
            letters.every(interval) { tick(RepeatTick(step: .word, isFirst: false)) }
        }
    }

    func stop() {
        letters.cancel()
        words.cancel()
        isRunning = false
    }
}
