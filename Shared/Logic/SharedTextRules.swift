import Foundation
import KeyboardCore

/// What has been typed into the emoji search.
struct SearchQuery: Equatable {
    private(set) var text = ""

    mutating func type(_ character: String) { text += character }

    mutating func space() {
        guard let last = text.last, last != " " else { return }
        text += " "
    }

    mutating func deleteBackward() {
        if !text.isEmpty { text.removeLast() }
    }

    /// Removes the last word and any spaces after it, like a long hold on delete.
    mutating func deleteWord() {
        text.removeLast(DeleteRules.wordSpan(before: text).count)
    }

    mutating func clear() { text = "" }
}

enum Accents {
    private static let table: [Character: [String]] = [
        "a": ["à", "á", "â", "ä", "ã", "å", "ā", "æ"],
        "c": ["ç", "ć", "č"],
        "e": ["è", "é", "ê", "ë", "ē", "ė", "ę"],
        "i": ["ì", "í", "î", "ï", "ī", "į"],
        "l": ["ł"],
        "n": ["ñ", "ń"],
        "o": ["ò", "ó", "ô", "ö", "õ", "ø", "ō", "œ"],
        "s": ["ß", "ś", "š"],
        "u": ["ù", "ú", "û", "ü", "ū"],
        "y": ["ý", "ÿ"],
        "z": ["ž", "ź", "ż"],
    ]

    /// Choices for a letter, in the letter's own case. Empty when it has none.
    static func choices(for letter: String) -> [String] {
        guard letter.count == 1, let base = letter.lowercased().first,
              let list = table[base] else { return [] }
        return letter == letter.lowercased() ? list : list.map { $0 == "ß" ? "ẞ" : $0.uppercased() }
    }
}
