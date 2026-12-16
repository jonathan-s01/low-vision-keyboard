import Foundation

public struct SpeechSettings: Codable, Hashable, Sendable {
    public var speaksCharacters = true
    public var speaksWords = true
    /// Says the character that was just removed, in a lower pitch.
    public var speaksDeletedCharacters = true
    /// Says what is left of the word after a delete.
    public var speaksRemainingWord = false
    /// Covers emoji and saved text.
    public var speaksInsertedItems = true
    /// From 0 to 1. 0.5 is the normal rate.
    public var rate = 0.5
    public var volume = 1.0
    public var voiceIdentifier: String?
    public var speaksWhileVoiceOverRuns = false
    /// Keys that are spoken even when saying every character is off. See `AlwaysSpeakGroup`.
    public var alwaysSpeak: [KeySelector] = []

    public init() {}
}

/// One piece of speech. Deleted text uses a lower pitch, as VoiceOver does.
public struct Utterance: Hashable, Sendable {
    public enum Pitch: Hashable, Sendable { case normal, low }
    public let text: String
    public let pitch: Pitch

    public init(_ text: String, pitch: Pitch = .normal) {
        self.text = text
        self.pitch = pitch
    }
}

/// Decides what to say. It never talks to iOS, so every rule can be tested.
///
/// `contextBefore` is the text before the cursor that iOS gives the keyboard. It is nil when
/// the app hides it, and then the planner uses its own record of what was typed.
public struct SpeechPlanner: Sendable {
    public var settings: SpeechSettings
    /// What this keyboard typed since the cursor last moved.
    public private(set) var typedBuffer = ""

    public init(settings: SpeechSettings = SpeechSettings()) {
        self.settings = settings
    }

    /// The delete key says what it removed, either because that is on or because Delete is always spoken.
    private var speaksDeleted: Bool { settings.speaksDeletedCharacters || settings.alwaysSpeaksDelete }

    /// Call when the cursor moves or the text field changes.
    public mutating func reset() {
        typedBuffer = ""
    }

    /// For one typed character. `contextBefore` is from before the insertion.
    public mutating func inserted(_ text: String, contextBefore: String?) -> [Utterance] {
        let before = contextBefore ?? typedBuffer
        defer { record(text) }
        let speaksKey = settings.speaksCharacters || settings.alwaysSpeaks(typed: text)
        if text.allSatisfy(Self.isWordCharacter) {
            return speaksKey ? [Utterance(CharacterNames.spokenName(for: text))] : []
        }
        let word = finishedWord(context: before)
        var result: [Utterance] = []
        if settings.speaksWords, !word.isEmpty { result.append(Utterance(word)) }
        // Saying "space" after every word is noise, so the finished word replaces it.
        let isBlank = text.allSatisfy(\.isWhitespace)
        if speaksKey, !(isBlank && !result.isEmpty) {
            result.append(Utterance(CharacterNames.spokenName(for: text)))
        }
        return result
    }

    /// For a whole word from a swipe or a correction.
    public mutating func insertedWord(_ word: String) -> [Utterance] {
        record(word)
        return settings.speaksWords ? [Utterance(word)] : []
    }

    /// For emoji and saved text. `name` is spoken, not the text itself.
    public mutating func insertedItem(_ text: String, name: String) -> [Utterance] {
        record(text)
        return settings.speaksInsertedItems ? [Utterance(name)] : []
    }

    /// `contextBefore` is from before the deletion.
    public mutating func deletedBackward(contextBefore: String?) -> [Utterance] {
        let before = contextBefore ?? typedBuffer
        if !typedBuffer.isEmpty { typedBuffer.removeLast() }
        guard let removed = before.last else { return [] }
        var result: [Utterance] = []
        if speaksDeleted {
            result.append(Utterance(CharacterNames.spokenName(for: String(removed)), pitch: .low))
        }
        if settings.speaksRemainingWord {
            let word = Self.trailingWord(in: String(before.dropLast()))
            if !word.isEmpty { result.append(Utterance(word)) }
        }
        return result
    }

    /// For removing a swiped word in one go.
    public mutating func deletedWord(_ word: String) -> [Utterance] {
        typedBuffer.removeLast(min(word.count, typedBuffer.count))
        return speaksDeleted ? [Utterance(word, pitch: .low)] : []
    }

    /// For a word-level delete. Says the deleted word once, in the lower pitch, never each letter.
    /// Only spaces or punctuation are named instead.
    public mutating func deletedText(_ removed: String) -> [Utterance] {
        typedBuffer.removeLast(min(removed.count, typedBuffer.count))
        guard speaksDeleted, !removed.isEmpty else { return [] }
        let word = DeleteRules.word(in: removed)
        if !word.isEmpty { return [Utterance(word, pitch: .low)] }
        let names = removed.prefix(3).map { CharacterNames.spokenName(for: String($0)) }
        return [Utterance(names.joined(separator: " "), pitch: .low)]
    }

    /// Our own record is always up to date, while iOS can lag behind fast typing. So it wins
    /// whenever it holds the start of the word.
    private func finishedWord(context: String) -> String {
        let own = Self.trailingWord(in: typedBuffer)
        return own.count < typedBuffer.count ? own : Self.trailingWord(in: context)
    }

    /// Keeps only enough to know the current word.
    private mutating func record(_ text: String) {
        typedBuffer = String((typedBuffer + text).suffix(100))
    }

    public static func trailingWord(in text: String) -> String {
        String(text.reversed().prefix(while: isWordCharacter).reversed())
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "'" || character == "’"
    }
}
