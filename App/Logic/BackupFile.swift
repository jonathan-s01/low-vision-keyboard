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
        case newerVersion

        var message: String {
            switch self {
            case .tooLarge: "That file is too big. Backup files are under 5 MB. Nothing was changed."
            case .unreadable: "That file could not be opened. Nothing was changed."
            case .notABackup: "That file isn't a backup from this app, or it is damaged. Nothing was changed."
            case .newerVersion: "That backup was made by a newer version of this app, so this version can't restore it. Update the app, then try again. Nothing was changed."
            }
        }
    }

    static let currentVersion = 1
    static let maxExtraKeys = 100

    struct RestoreResult {
        var settings: KeyboardSettings
        var notes: [String]
        /// Nil when the file has no list of words: the person's words are then left as they are.
        var myWords: CustomWords?
        /// Nil when the file has no typo fixes: the person's fixes are then left as they are.
        var typoFixes: PersonalCorrections?

        init(settings: KeyboardSettings, notes: [String], myWords: CustomWords? = nil, typoFixes: PersonalCorrections? = nil) {
            self.settings = settings
            self.notes = notes
            self.myWords = myWords
            self.typoFixes = typoFixes
        }
    }

    private struct Envelope: Encodable {
        var format: String
        var version: Int
        var settings: KeyboardSettings
        var myWords: CustomWords?
        var typoFixes: PersonalCorrections?
    }

    /// `myWords` and `typoFixes` are left out of the file when nil.
    static func export(_ settings: KeyboardSettings, myWords: CustomWords? = nil,
                       typoFixes: PersonalCorrections? = nil) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(format: formatName, version: currentVersion, settings: settings,
                                           myWords: myWords, typoFixes: typoFixes))
    }

    /// What the confirmation says is in the file and what will be replaced.
    static func confirmationText(for result: RestoreResult) -> String {
        var parts = ["\(result.settings.themes.count) themes", "\(result.settings.savedText.count) saved texts"]
        var replaced = "your settings and saved text"
        if let words = result.myWords {
            parts.append("\(words.added.count) of your words and \(words.names.count) contact names")
            replaced += ", My words and contact names"
        }
        if let fixes = result.typoFixes {
            parts.append("\(fixes.count) typo \(fixes.count == 1 ? "fix" : "fixes")")
            replaced += ", and My typo fixes"
        }
        var text = "The backup has " + parts.joined(separator: ", ") + ". Restoring replaces \(replaced)."
        if result.myWords == nil || result.typoFixes == nil {
            let missing = [result.myWords == nil ? "My words and contact names" : nil,
                           result.typoFixes == nil ? "My typo fixes" : nil].compactMap { $0 }
            text += " The file has no " + missing.joined(separator: " or ") + ", so yours stay as they are."
        }
        text += " Swipe practice is not in a backup and is not changed."
        if !result.notes.isEmpty { text += " " + result.notes.joined(separator: " ") }
        return text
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
              object["format"] as? String == formatName,
              let version = object["version"] as? Int, version >= 1 else {
            throw Failure.notABackup
        }
        guard version <= currentVersion else { throw Failure.newerVersion }
        guard let inner = object["settings"] as? [String: Any],
              let innerData = try? JSONSerialization.data(withJSONObject: inner),
              let settings = try? KeyboardSettings.decoded(from: innerData) else {
            throw Failure.notABackup
        }
        var result = sanitized(settings)
        restoreLists(from: object, into: &result)
        return result
    }

    /// Reads My words and My typo fixes from the file, cleaned like a file import. Anything missing or
    /// the wrong shape leaves that list as nil, which means the person's own list is not touched.
    private static func restoreLists(from object: [String: Any], into result: inout RestoreResult) {
        func strings(_ value: Any?) -> [String] { (value as? [Any])?.compactMap { $0 as? String } ?? [] }
        func count(_ value: Any?) -> Int { (value as? [Any])?.count ?? 0 }

        if let raw = object["myWords"] as? [String: Any] {
            let words = CustomWords(added: strings(raw["added"]), names: strings(raw["names"]),
                                    excluded: strings(raw["excluded"]))
            let given = count(raw["added"]) + count(raw["names"])
            if words.added.count + words.names.count < given {
                result.notes.append("Some words or names in the file were not valid, were repeated, or were over the limit, and were left out.")
            }
            result.myWords = words
        }
        if let raw = object["typoFixes"] as? [String: Any] {
            var list = (raw["pairs"] as? [Any]) ?? []
            if list.count > PersonalCorrections.maxPairs {
                list = Array(list.prefix(PersonalCorrections.maxPairs))
                result.notes.append("Only the first \(PersonalCorrections.maxPairs) typo fixes were kept.")
            }
            if let data = try? JSONSerialization.data(withJSONObject: ["version": 1, "pairs": list]),
               let parsed = try? PersonalCorrections.parse(data) {
                result.typoFixes = parsed.corrections
                if parsed.skipped > 0 {
                    result.notes.append("\(parsed.skipped) typo fixes in the file were not valid and were left out.")
                }
            } else {
                result.notes.append("The typo fixes in the file could not be read, so yours were not changed.")
            }
        }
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
        result.suggestions = sanitized(settings.suggestions)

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
        t.tapCorrection = TapCorrection(x: t.tapCorrection.x.map { ThemeFile.clamp($0, -TapCorrection.limit...TapCorrection.limit, fallback: 0) },
                                        y: t.tapCorrection.y.map { ThemeFile.clamp($0, -TapCorrection.limit...TapCorrection.limit, fallback: 0) }).clamped
        t.heightFraction = ThemeFile.clamp(t.heightFraction, 0.25...0.5, fallback: 0.4)
        t.emojiSize = ThemeFile.clamp(t.emojiSize, 24...80, fallback: 44)
        t.emojiSearchSize = ThemeFile.clamp(t.emojiSearchSize, 20...64, fallback: 32)
        t.correctionSoundVolume = ThemeFile.clamp(t.correctionSoundVolume, CorrectionChime.volumeRange, fallback: 0.8)
        t.correctionSoundPitch = ThemeFile.clamp(t.correctionSoundPitch, CorrectionChime.pitchRange, fallback: 0).rounded()
        t.emojiKeyboardHeightFraction = ThemeFile.clamp(t.emojiKeyboardHeightFraction, 0.25...0.6, fallback: 0.4)
        t.customLayouts = sanitized(t.customLayouts)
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

    /// Pages with no more rows and keys than the editor allows, and repaired so the keyboard still works.
    static func sanitized(_ layouts: CustomLayouts) -> CustomLayouts {
        var cleaned = layouts
        for page in LayoutRules.pages {
            cleaned[page] = LayoutRules.repair(Array(layouts[page].prefix(LayoutRules.maxRows)).map {
                Array($0.prefix(LayoutRules.maxKeysPerRow))
            }, page: page)
        }
        return cleaned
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
                let valid = ids.filter { valid.contains($0) }
                let kept = valid.count <= maxExtraKeys ? valid : Set(valid.sorted().prefix(maxExtraKeys))
                if !kept.isEmpty, !result.contains(.keys(kept)) { result.append(.keys(kept)) }
            default:
                break
            }
        }
        return result
    }

    /// Count and text size inside their limits.
    static func sanitized(_ suggestions: SuggestionSettings) -> SuggestionSettings {
        suggestions.clamped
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
