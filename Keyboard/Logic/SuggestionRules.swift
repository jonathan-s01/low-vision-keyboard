import Foundation

/// The text decisions behind word suggestions, kept apart from the text field so they can be tested.
enum SuggestionRules {
    /// What to change in the text field: delete this many characters, then type `insert`.
    struct Edit: Equatable {
        var deleteCount: Int
        var insert: String
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character == "'" || character == "\u{2019}"
    }

    /// The letters being typed at the end of `text`. Empty when there is no word to complete: nothing
    /// typed, a number or an @ name, a hashtag, a path or an address.
    static func partialWord(in text: String) -> String {
        let run = String(text.reversed().prefix(while: isWordCharacter).reversed())
        let partial = String(run.drop(while: { $0 == "'" || $0 == "\u{2019}" }))
        guard !partial.isEmpty else { return "" }
        let before = text.dropLast(partial.count)
        if let last = before.last, last.isNumber || "@#/_.\\".contains(last) { return "" }
        return partial
    }

    /// The word before the one being typed, only when a space separates them. Nil at the start of a line.
    static func previousWord(before partial: String, in text: String) -> String? {
        let head = text.hasSuffix(partial) ? String(text.dropLast(partial.count)) : text
        guard let last = head.last, last == " " || last == "\u{00A0}" else { return nil }
        return head.split(whereSeparator: \.isWhitespace).last.map(String.init)
    }

    /// True when the first word of `text` may be cut off, as the kept tail is only a few characters.
    static func previousWordMayBeCut(in text: String, tailLength: Int) -> Bool {
        text.count >= tailLength && !text.dropFirst().contains(where: \.isWhitespace)
    }

    /// Tapping a suggestion: the typed letters are replaced by the word and a space.
    static func acceptance(typed: String, word: String) -> Edit {
        Edit(deleteCount: typed.count, insert: word + " ")
    }

    /// Delete straight after: the word and its space go, and the letters typed come back.
    static func undo(typed: String, word: String) -> Edit {
        Edit(deleteCount: word.count + 1, insert: typed)
    }

    /// Next words are only offered right after one space, not after a line break or punctuation.
    static func offersNextWords(after text: String) -> Bool {
        guard text.last == " ", let before = text.dropLast().last else { return false }
        return before.isLetter || before.isNumber
    }
}
