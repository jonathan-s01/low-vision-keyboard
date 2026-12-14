import Foundation

public enum CursorMove: String, Codable, Hashable, Sendable, CaseIterable {
    case characterBack, characterForward, wordBack, wordForward, paragraphStart, paragraphEnd
}

/// Works out cursor moves from the text iOS lets the keyboard see. iOS gives no line positions,
/// so moving up or down by screen line isn't possible.
public enum CursorMovement {
    /// The text the cursor passes over, in reading order. Empty when there is nowhere to go.
    public static func passedText(for move: CursorMove, before: String, after: String) -> String {
        switch move {
        case .characterBack: String(before.suffix(1))
        case .characterForward: String(after.prefix(1))
        case .wordBack: String(wordSpan(in: before.reversed()).reversed())
        case .wordForward: String(wordSpan(in: Array(after)))
        case .paragraphStart: String(before.reversed().prefix { !$0.isNewline }.reversed())
        case .paragraphEnd: String(after.prefix { !$0.isNewline })
        }
    }

    /// What to say after a move: the character passed over, or the words.
    public static func utterance(for move: CursorMove, passed: String) -> Utterance {
        guard !passed.isEmpty else {
            return Utterance(move == .characterBack || move == .wordBack || move == .paragraphStart
                ? "start" : "end", pitch: .low)
        }
        let text = passed.trimmingCharacters(in: .whitespacesAndNewlines)
        return Utterance(text.count <= 1 ? CharacterNames.spokenName(for: text.isEmpty ? String(passed.prefix(1)) : text)
            : text)
    }

    /// The sentence that ends at the cursor, or the last finished one after a space.
    public static func lastSentence(in text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var last = ""
        trimmed.enumerateSubstrings(in: trimmed.startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence { last = sentence }
        }
        return last.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Gaps first, then one word, measured away from the cursor.
    private static func wordSpan(in characters: [Character]) -> ArraySlice<Character> {
        func isWord(_ character: Character) -> Bool {
            character.isLetter || character.isNumber || character == "'" || character == "’"
        }
        let gap = characters.prefix { !isWord($0) }.count
        let word = characters[gap...].prefix(while: isWord).count
        return characters.prefix(gap + word)
    }
}
