import Foundation

/// How a long hold on delete behaves. Short holds delete a character at a time. After a second,
/// longer hold, each repeat removes a whole word, the way Apple's keyboard does.
public enum DeleteRules {
    /// The least time between the start of repeating and the switch to words, in seconds.
    public static let minimumCharacterPhase = 0.5

    /// The text one word-level delete removes: any spaces or punctuation just before the cursor,
    /// then the word in front of them. A new line is removed on its own, so a line break is never
    /// swallowed together with the word before it. Empty when there is nothing before the cursor.
    public static func wordSpan(before: String) -> String {
        guard let last = before.last else { return "" }
        if last.isNewline { return String(last) }
        let characters = Array(before.reversed())
        let gap = characters.prefix { !isWordCharacter($0) && !$0.isNewline }.count
        let word = characters[gap...].prefix(while: isWordCharacter).count
        return String(characters.prefix(gap + word).reversed())
    }

    /// The word inside removed text, or empty when it was only spaces or punctuation.
    public static func word(in removed: String) -> String {
        SpeechPlanner.trailingWord(in: removed.trimmingCharacters(in: .whitespacesAndNewlines).trimmingTrailingPunctuation())
    }

    /// Seconds from the first touch at which words begin, never sooner than half a second after
    /// repeating starts.
    public static func fastThreshold(requested: Double, repeatStart: Double) -> Double {
        max(requested, repeatStart + minimumCharacterPhase)
    }

    /// Words take longer to say and are easier to follow than letters, so they repeat more slowly
    /// than letters do, but still follow the person's repeat speed.
    public static func wordInterval(characterInterval: Double) -> Double {
        max(0.3, min(characterInterval * 2.5, 0.6))
    }

    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "'" || character == "’"
    }
}

private extension String {
    func trimmingTrailingPunctuation() -> String {
        var text = self
        while let last = text.last, !DeleteRules.isWordCharacter(last) { text.removeLast() }
        return text
    }
}
