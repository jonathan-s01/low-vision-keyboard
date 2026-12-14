import Foundation

public struct SpeechSettings: Codable, Hashable, Sendable {
    public var speaksCharacters = true
    public var speaksWords = true
    /// Says the character that was just removed.
    public var speaksDeletedCharacters = true
    /// Says what is left of the word after a delete.
    public var speaksRemainingWord = true
    /// From 0 to 1. 0.5 is the normal rate.
    public var rate = 0.5
    public var voiceIdentifier: String?

    public init() {}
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

    /// Call when the cursor moves or the text field changes.
    public mutating func reset() {
        typedBuffer = ""
    }

    /// `contextBefore` is from before the insertion.
    public mutating func inserted(_ text: String, contextBefore: String?) -> String? {
        let before = contextBefore ?? typedBuffer
        typedBuffer += text
        if text.allSatisfy(Self.isWordCharacter) {
            return settings.speaksCharacters ? CharacterNames.spokenName(for: text) : nil
        }
        let word = Self.trailingWord(in: before)
        var parts: [String] = []
        if settings.speaksWords, !word.isEmpty { parts.append(word) }
        // Saying "space" after every word is noise, so the finished word replaces it.
        let isBlank = text.allSatisfy(\.isWhitespace)
        if settings.speaksCharacters, !(isBlank && !parts.isEmpty) {
            parts.append(CharacterNames.spokenName(for: text))
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// `contextBefore` is from before the deletion.
    public mutating func deletedBackward(contextBefore: String?) -> String? {
        let before = contextBefore ?? typedBuffer
        if !typedBuffer.isEmpty { typedBuffer.removeLast() }
        guard let removed = before.last else { return nil }
        var parts: [String] = []
        if settings.speaksDeletedCharacters {
            parts.append(CharacterNames.spokenName(for: String(removed)))
        }
        if settings.speaksRemainingWord {
            let word = Self.trailingWord(in: String(before.dropLast()))
            if !word.isEmpty { parts.append(word) }
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    static func trailingWord(in text: String) -> String {
        String(text.reversed().prefix(while: isWordCharacter).reversed())
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "'" || character == "’"
    }
}
