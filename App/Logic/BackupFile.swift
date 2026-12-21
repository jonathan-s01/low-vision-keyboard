import Foundation
import KeyboardCore

/// Saves all settings to one file and reads one back. A file from outside is never trusted.
enum BackupFile {
    static let maxBytes = 5_000_000
    static let formatName = "accessible-keyboard-backup"
    static let maxThemes = 50
    static let maxSavedText = 200
    static let maxNameLength = 100
    static let maxSavedTextLength = 5_000
    static let maxVoiceIdentifierLength = 200

    enum Failure: Error, Equatable {
        case tooLarge
        case unreadable
        case notABackup

        var message: String {
            switch self {
            case .tooLarge: "That file is too big. Backup files are under 5 MB. Nothing was changed."
            case .unreadable: "That file could not be opened. Nothing was changed."
            case .notABackup: "That file isn't a backup from this app, or it is damaged. Nothing was changed."
            }
        }
    }

    struct RestoreResult {
        var settings: KeyboardSettings
        var notes: [String]
    }

    private struct Envelope: Encodable {
        var format: String
        var version: Int
        var settings: KeyboardSettings
    }

    static func export(_ settings: KeyboardSettings) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(format: formatName, version: 1, settings: settings))
    }

    static func fileName(on date: Date = Date()) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "Accessible Keyboard backup %04d-%02d-%02d.json",
                      parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Checks and cleans a backup. Throws when it is not one.
    static func restore(from data: Data) throws -> RestoreResult {
        guard data.count <= maxBytes else { throw Failure.tooLarge }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["format"] as? String == formatName, object["version"] as? Int == 1,
              let inner = object["settings"] as? [String: Any],
              let innerData = try? JSONSerialization.data(withJSONObject: inner),
              let settings = try? KeyboardSettings.decoded(from: innerData) else {
            throw Failure.notABackup
        }
        return sanitized(settings)
    }

    static func sanitized(_ settings: KeyboardSettings) -> RestoreResult {
        var notes: [String] = []
        var result = settings

        var seen: Set<UUID> = []
        var themes: [Theme] = []
        for theme in settings.themes.prefix(maxThemes) {
            var cleaned = ThemeFile.sanitized(theme, keepingIDs: true).theme
            if !seen.insert(cleaned.id).inserted { cleaned.id = UUID() }
            themes.append(cleaned)
        }
        if settings.themes.count > maxThemes { notes.append("Only the first \(maxThemes) themes were kept.") }
        if themes.isEmpty { themes = Theme.starters }
        result.themes = themes
        if !themes.contains(where: { $0.id == result.activeThemeID }) { result.activeThemeID = themes[0].id }
        if let dark = result.darkThemeID, !themes.contains(where: { $0.id == dark }) { result.darkThemeID = nil }

        result.typing = sanitized(settings.typing)
        result.speech = sanitized(settings.speech)

        let emoji = settings.favoriteEmoji.emoji.filter { EmojiCheck.isSingleEmoji($0) }
        result.favoriteEmoji = FavoriteEmoji(emoji)

        var ids: Set<UUID> = []
        var texts: [SavedText] = []
        for item in settings.savedText.prefix(maxSavedText) {
            var cleaned = item
            cleaned.name = String(item.name.prefix(maxNameLength))
            cleaned.text = String(item.text.prefix(maxSavedTextLength))
            if let emoji = item.emoji, !EmojiCheck.isSingleEmoji(emoji) { cleaned.emoji = nil }
            if !ids.insert(cleaned.id).inserted { cleaned.id = UUID() }
            texts.append(cleaned)
        }
        if settings.savedText.count > maxSavedText { notes.append("Only the first \(maxSavedText) saved texts were kept.") }
        result.savedText = texts
        return RestoreResult(settings: result, notes: notes)
    }

    static func sanitized(_ typing: TypingSettings) -> TypingSettings {
        var t = typing
        t.swipeTrailWidth = ThemeFile.clamp(t.swipeTrailWidth, 0...20, fallback: 8)
        t.restDelay = ThemeFile.clamp(t.restDelay, 0.1...1, fallback: 0.35)
        t.swipeOffset = SwipeOffset(x: ThemeFile.clamp(t.swipeOffset.x, -SwipeOffset.limit...SwipeOffset.limit, fallback: 0),
                                    y: ThemeFile.clamp(t.swipeOffset.y, -SwipeOffset.limit...SwipeOffset.limit, fallback: 0))
        t.heightFraction = ThemeFile.clamp(t.heightFraction, 0.25...0.5, fallback: 0.4)
        t.emojiSize = ThemeFile.clamp(t.emojiSize, 24...80, fallback: 44)
        if t.emojiCategoryBarHeight != 0 {
            t.emojiCategoryBarHeight = ThemeFile.clamp(t.emojiCategoryBarHeight, TypingSettings.emojiCategoryBarHeightRange, fallback: 0)
        }
        t.deleteRepeatDelay = ThemeFile.clamp(t.deleteRepeatDelay, 0.2...1.5, fallback: 0.5)
        t.deleteRepeatInterval = ThemeFile.clamp(t.deleteRepeatInterval, 0.03...0.4, fallback: 0.12)
        t.deleteFastDelay = ThemeFile.clamp(t.deleteFastDelay, 1...6, fallback: 2)
        t.speakLastWordDelay = ThemeFile.clamp(t.speakLastWordDelay, 0.1...1, fallback: 0.25)
        t.savedTextHoldDelay = ThemeFile.clamp(t.savedTextHoldDelay, 0.2...1.5, fallback: 0.4)
        return t
    }

    /// Only categories and key ids can be chosen in the app, so nothing else is kept. Ids that aren't
    /// keys are dropped, and the list stays short.
    static func sanitizedAlwaysSpeak(_ selectors: [KeySelector]) -> [KeySelector] {
        var result: [KeySelector] = []
        let valid = Set(AlwaysSpeak.knownKeyIDs).union(["return", "backspace", "space"])
        for selector in selectors.prefix(40) {
            switch selector {
            case .category:
                if !result.contains(selector) { result.append(selector) }
            case .keys(let ids):
                let kept = ids.filter { valid.contains($0) }
                if !kept.isEmpty, !result.contains(.keys(kept)) { result.append(.keys(kept)) }
            default:
                break
            }
        }
        return result
    }

    static func sanitized(_ speech: SpeechSettings) -> SpeechSettings {
        var s = speech
        s.rate = ThemeFile.clamp(s.rate, 0...1, fallback: 0.5)
        s.volume = ThemeFile.clamp(s.volume, 0...1, fallback: 1)
        if let id = s.voiceIdentifier, id.count > maxVoiceIdentifierLength { s.voiceIdentifier = nil }
        s.alwaysSpeak = sanitizedAlwaysSpeak(s.alwaysSpeak)
        return s
    }
}
