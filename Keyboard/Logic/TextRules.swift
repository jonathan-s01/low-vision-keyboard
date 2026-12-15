import CoreGraphics
import Foundation
import KeyboardCore

/// What a field asks for, without depending on UIKit.
enum CapitalsRule: Equatable {
    case none, words, sentences, allCharacters
}

enum AutoCapitals {
    /// `before` is the text before the cursor.
    static func wantsCapital(rule: CapitalsRule, before: String) -> Bool {
        switch rule {
        case .none:
            return false
        case .allCharacters:
            return true
        case .words:
            return before.last?.isWhitespace ?? true
        case .sentences:
            guard !before.isEmpty else { return true }
            let trailing = before.reversed().prefix(while: \.isWhitespace)
            if trailing.contains(where: \.isNewline) { return true }
            guard !trailing.isEmpty else { return false }
            guard let last = before.dropLast(trailing.count).last else { return true }
            return ".!?。".contains(last)
        }
    }
}

enum DoubleSpace {
    static let window: TimeInterval = 2

    /// True when a second space should turn "word " into "word. ".
    static func shouldReplace(before: String, lastWasSpace: Bool, elapsed: TimeInterval) -> Bool {
        guard lastWasSpace, elapsed <= window, before.last == " " else { return false }
        guard let previous = before.dropLast().last else { return false }
        return previous.isLetter || previous.isNumber || ")\"'”’".contains(previous)
    }
}

enum PageRules {
    /// Apple's habit: a symbol then space goes back to letters. Digits stay, for numbers like "10 20".
    static func pageAfterSpace(current: KeyboardPageKind, lastTyped: Character?) -> KeyboardPageKind? {
        guard current == .symbolic, let lastTyped else { return nil }
        return lastTyped.isNumber || lastTyped.isWhitespace ? nil : .letters
    }
}

enum KeyboardPageKind: Equatable {
    case letters, symbolic
}

enum SwipeInsertion {
    private static let openers: Set<Character> = ["(", "[", "{", "“", "‘", "¿", "¡", "\"", "-", "/", "@", "#"]

    /// `before` is nil when the app hides its text. Then `lastTyped` is all we know.
    static func needsLeadingSpace(before: String?, lastTyped: Character?) -> Bool {
        let last: Character?
        if let before { last = before.last } else { last = lastTyped }
        guard let last else { return false }
        return !last.isWhitespace && !openers.contains(last)
    }

    /// A tapped letter or digit straight after a swiped word needs a space first, as Apple does.
    /// Punctuation attaches directly.
    static func needsSpaceBeforeTyped(_ text: String, afterSwipe: Bool) -> Bool {
        guard afterSwipe, let first = text.first else { return false }
        return first.isLetter || first.isNumber
    }
}

/// The person's own text replacements and names, from UILexicon.
struct LexiconIndex: Equatable {
    enum Match: Equatable { case none, keep, replace(String) }

    /// Lower-case typed text to what replaces it. Equal text means "a known word".
    var entries: [String: String] = [:]

    func match(_ word: String) -> Match {
        guard let replacement = entries[word.lowercased()] else { return .none }
        return replacement.lowercased() == word.lowercased() ? .keep : .replace(replacement)
    }
}

enum AutocorrectRules {
    static let triggers: Set<Character> = [" ", "\n", ".", ",", "?", "!", ";", ":"]

    static func isTrigger(_ text: String) -> Bool {
        text.count == 1 && triggers.contains(text[text.startIndex])
    }

    /// Letters and apostrophes only, and not a shouted word like "NASA".
    static func isCorrectable(_ word: String) -> Bool {
        guard !word.isEmpty,
              word.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" }),
              word.contains(where: \.isLetter) else { return false }
        return !(word.count > 1 && word == word.uppercased())
    }

    /// False for fields where a changed word would do harm.
    static func allowsField(autocorrectionOff: Bool, keyboardBlocks: Bool, isSecure: Bool) -> Bool {
        !autocorrectionOff && !keyboardBlocks && !isSecure
    }

    /// `find` is the corrector, given the lower-case word.
    /// `isName` is a word whose first letter the person capitalised with shift. It only
    /// ever gains an apostrophe, so "Dont" becomes "Don't" but names are left alone.
    static func correction(for typed: String, restored: Set<String>, lexicon: LexiconIndex,
                           isName: Bool = false, find: (String) -> String?) -> String? {
        guard isCorrectable(typed), !restored.contains(typed.lowercased()) else { return nil }
        switch lexicon.match(typed) {
        case .keep:
            return nil
        case .replace(let text):
            return text == typed ? nil : text
        case .none:
            guard let found = find(typed.lowercased()) else { return nil }
            let result = matchCase(typed: typed, corrected: found)
            if isName && !onlyAddsApostrophe(typed: typed, corrected: result) { return nil }
            return result == typed ? nil : result
        }
    }

    static func onlyAddsApostrophe(typed: String, corrected: String) -> Bool {
        let marks: Set<Character> = ["'", "’"]
        guard !typed.contains(where: marks.contains), corrected.contains(where: marks.contains) else { return false }
        return corrected.filter { !marks.contains($0) }.lowercased() == typed.lowercased()
    }

    /// "Teh" becomes "The" and "TEH" becomes "THE". Words that always have capitals stay as they are.
    static func matchCase(typed: String, corrected: String) -> String {
        guard corrected == corrected.lowercased() else { return corrected }
        if typed.count > 1, typed == typed.uppercased() { return corrected.uppercased() }
        if typed.first?.isUppercase == true { return corrected.prefix(1).uppercased() + corrected.dropFirst() }
        return corrected
    }
}

enum NeighborMap {
    /// Letters whose keys touch or nearly touch. Staggered rows count, keys two apart don't.
    static func make(frames: [Character: CGRect]) -> [Character: Set<Character>] {
        var result: [Character: Set<Character>] = [:]
        for (letter, frame) in frames {
            for (other, otherFrame) in frames where other != letter {
                let dx = (otherFrame.midX - frame.midX) / max(frame.width, 1)
                let dy = (otherFrame.midY - frame.midY) / max(frame.height, 1)
                if dx * dx + dy * dy <= 1.69 { result[letter, default: []].insert(other) }
            }
        }
        return result
    }
}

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
        return letter == letter.lowercased() ? list : list.map { $0.uppercased() }
    }
}

/// Short record of recent edits so we can tell our own changes from the app's.
struct OwnEditTracker {
    static let window: TimeInterval = 0.35
    private var last: TimeInterval?

    mutating func noteEdit(at time: TimeInterval) { last = time }

    func isOwn(at time: TimeInterval) -> Bool {
        guard let last else { return false }
        return time - last <= Self.window
    }
}

/// Holds jobs in the order they were asked for. A slot can be reserved now and filled later,
/// and nothing after it runs until it is filled.
struct OrderedQueue<Value> {
    private struct Slot {
        let id: Int
        var value: Value?
    }

    private var slots: [Slot] = []
    private var nextID = 0

    var isEmpty: Bool { slots.isEmpty }

    mutating func reserve() -> Int {
        defer { nextID += 1 }
        slots.append(Slot(id: nextID, value: nil))
        return nextID
    }

    mutating func fill(_ id: Int, with value: Value) {
        guard let index = slots.firstIndex(where: { $0.id == id }) else { return }
        slots[index].value = value
    }

    mutating func append(_ value: Value) {
        slots.append(Slot(id: nextID, value: value))
        nextID += 1
    }

    /// Takes every ready value from the front, stopping at the first empty slot.
    mutating func takeReady() -> [Value] {
        var ready: [Value] = []
        while let first = slots.first, let value = first.value {
            ready.append(value)
            slots.removeFirst()
        }
        return ready
    }
}

enum CursorOffset {
    /// The offset to hand to `adjustTextPosition`. It counts UTF-16 units, which matches how
    /// Apple documents the offset. Whether an emoji counts as one step or two needs a phone test.
    /// Without any context, only the plain arrows move, by one.
    static func value(for move: CursorMove, passed: String, hasContext: Bool) -> Int {
        let forward = move == .characterForward || move == .wordForward || move == .paragraphEnd
            || move == .lineDown
        guard hasContext else {
            switch move {
            case .characterBack: return -1
            case .characterForward: return 1
            default: return 0
            }
        }
        return forward ? passed.utf16.count : -passed.utf16.count
    }

    /// For sliding on the space bar. `passed` is the text crossed.
    static func slide(forward: Bool, passed: String) -> Int {
        forward ? passed.utf16.count : -passed.utf16.count
    }
}

enum CursorSpeech {
    /// What to say after a move, or nil when the person's speech settings say nothing.
    static func utterance(for move: CursorMove, passed: String, speech: SpeechSettings,
                          line: String? = nil) -> Utterance? {
        if let line, !passed.isEmpty {
            // Up and down say the paragraph the cursor lands in.
            guard speech.speaksWords || speech.speaksCharacters else { return nil }
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            return Utterance(text.isEmpty ? "blank line" : text)
        }
        let utterance = CursorMovement.utterance(for: move, passed: passed)
        if passed.isEmpty { return speech.speaksCharacters || speech.speaksWords ? utterance : nil }
        let single = passed.trimmingCharacters(in: .whitespacesAndNewlines).count <= 1
        return (single ? speech.speaksCharacters : speech.speaksWords) ? utterance : nil
    }

    /// Sliding on the space bar says the last character passed.
    static func slideUtterance(forward: Bool, passed: String, speech: SpeechSettings) -> Utterance? {
        guard speech.speaksCharacters else { return nil }
        guard let character = forward ? passed.last : passed.first else {
            return Utterance(forward ? "end" : "start", pitch: .low)
        }
        return Utterance(CharacterNames.spokenName(for: String(character)))
    }
}
