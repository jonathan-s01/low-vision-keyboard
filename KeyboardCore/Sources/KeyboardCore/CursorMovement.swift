import Foundation

public enum CursorMove: String, Codable, Hashable, Sendable, CaseIterable {
    case characterBack, characterForward, wordBack, wordForward, paragraphStart, paragraphEnd
    case lineUp, lineDown
}

/// Works out cursor moves from the text iOS lets the keyboard see.
///
/// iOS gives a keyboard no screen positions, so it can't tell where a long paragraph wraps.
/// `lineUp` and `lineDown` therefore treat a line as the text between two newline characters:
/// a paragraph, however many screen lines it fills. They keep the same column (counted in
/// characters from the start of the paragraph) and, with no paragraph above or below in the
/// text iOS shows, go to the start or the end. The context iOS gives may also be only part of
/// a long document.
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
        case .lineUp: lineUpSpan(before: before)
        case .lineDown: lineDownSpan(before: before, after: after)
        }
    }

    /// The paragraph a line move lands in, for saying it aloud. Nil when it goes to the start or end.
    public static func destinationLine(for move: CursorMove, before: String, after: String) -> String? {
        let characters = Array(before)
        switch move {
        case .lineUp:
            guard let last = characters.lastIndex(where: \.isNewline) else { return nil }
            let start = characters[..<last].lastIndex(where: \.isNewline).map { $0 + 1 } ?? 0
            return String(characters[start..<last])
        case .lineDown:
            let following = Array(after)
            guard let newline = following.firstIndex(where: \.isNewline) else { return nil }
            let start = newline + 1
            let end = following[start...].firstIndex(where: \.isNewline) ?? following.count
            return String(following[start..<end])
        default:
            return nil
        }
    }

    /// The text between the cursor and the same column on the paragraph above.
    private static func lineUpSpan(before: String) -> String {
        let characters = Array(before)
        guard let last = characters.lastIndex(where: \.isNewline) else { return before }
        let column = characters.count - last - 1
        let start = characters[..<last].lastIndex(where: \.isNewline).map { $0 + 1 } ?? 0
        let target = start + min(column, last - start)
        return String(characters[target...])
    }

    /// The text between the cursor and the same column on the paragraph below.
    private static func lineDownSpan(before: String, after: String) -> String {
        let characters = Array(before)
        let column = characters.count - (characters.lastIndex(where: \.isNewline).map { $0 + 1 } ?? 0)
        let following = Array(after)
        guard let newline = following.firstIndex(where: \.isNewline) else { return after }
        let start = newline + 1
        let end = following[start...].firstIndex(where: \.isNewline) ?? following.count
        return String(following[..<(start + min(column, end - start))])
    }

    /// The last word before the cursor, skipping spaces and punctuation after it.
    public static func lastWord(in before: String) -> String {
        let reversed = Array(before.reversed())
        let gap = reversed.prefix { !isWordCharacter($0) }.count
        let word = reversed[gap...].prefix(while: isWordCharacter)
        return String(word.reversed())
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "'" || character == "’"
    }

    /// What to say after a move: the character passed over, or the words.
    public static func utterance(for move: CursorMove, passed: String) -> Utterance {
        guard !passed.isEmpty else {
            return Utterance(move == .characterBack || move == .wordBack || move == .paragraphStart
                || move == .lineUp ? "start" : "end", pitch: .low)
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
        let gap = characters.prefix { !isWordCharacter($0) }.count
        let word = characters[gap...].prefix(while: isWordCharacter).count
        return characters.prefix(gap + word)
    }
}
