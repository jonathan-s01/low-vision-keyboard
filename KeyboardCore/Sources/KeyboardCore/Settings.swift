import Foundation

/// Text that one button types, such as an email address.
public struct SavedText: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var text: String
    public var emoji: String?

    public init(id: UUID = UUID(), name: String, text: String, emoji: String? = nil) {
        self.id = id
        self.name = name
        self.text = text
        self.emoji = emoji
    }
}

/// Up to fifteen emoji, in an order that only the person changes. Files saved when the limit was ten
/// still load unchanged. A file saved when the limit was twenty keeps its first fifteen.
public struct FavoriteEmoji: Codable, Hashable, Sendable {
    public static let capacity = 15
    public private(set) var emoji: [String]

    public init(_ emoji: [String] = ["😀", "😂", "❤️", "👍", "🙏", "😊", "🎉", "😢", "🤔", "👋"]) {
        self.emoji = []
        emoji.forEach { add($0) }
    }

    public init(from decoder: Decoder) throws {
        self.init(try decoder.singleValueContainer().decode([String].self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(emoji)
    }

    /// Returns false when the block is full or already has this emoji.
    @discardableResult
    public mutating func add(_ item: String) -> Bool {
        guard emoji.count < Self.capacity, !emoji.contains(item) else { return false }
        emoji.append(item)
        return true
    }

    public mutating func remove(at index: Int) {
        guard emoji.indices.contains(index) else { return }
        emoji.remove(at: index)
    }

    /// For List's onMove. `destination` is an insertion point, as in `Array.move(fromOffsets:toOffset:)`.
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.filter { emoji.indices.contains($0) }.sorted()
        guard !moving.isEmpty else { return }
        let items = moving.map { emoji[$0] }
        let before = moving.filter { $0 < destination }.count
        for index in moving.reversed() { emoji.remove(at: index) }
        emoji.insert(contentsOf: items, at: min(max(destination - before, 0), emoji.count))
    }

    /// `destination` is the item's final index.
    public mutating func move(from source: Int, to destination: Int) {
        guard emoji.indices.contains(source), emoji.indices.contains(destination) else { return }
        emoji.insert(emoji.remove(at: source), at: destination)
    }
}

/// How big the bubble above a pressed key is.
public enum KeyPopupSize: String, Codable, Hashable, Sendable, CaseIterable {
    case small, medium, large, huge
}

public struct TypingSettings: Codable, Hashable, Sendable {
    public enum LabelCase: String, Codable, Hashable, Sendable { case alwaysCapitals, followsShift }

    public var arrangement = LetterArrangement.qwerty
    /// The pages the Custom arrangement uses. Kept when another arrangement is chosen.
    public var customLayouts = CustomLayouts()
    public var labelCase = LabelCase.alwaysCapitals
    public var typesOnTouch = false
    public var swipeTyping = true
    public var swipeTrailWidth = 8.0
    /// How long a finger rests before sliding finds keys instead of swiping a word.
    public var restDelay = 0.35
    /// Where this person's swipes land, found by Swipe practice. Taken off a swipe before it is decoded.
    public var swipeOffset = SwipeOffset.zero
    /// Where this person's taps land, found by Tap practice. Taken off a touch before the keyboard works
    /// out which key it hit, for taps and for the key under a finger. Swipes use `swipeOffset` instead.
    public var tapCorrection = TapCorrection.zero
    public var deleteRemovesSwipedWord = true
    public var automaticCapitals = true
    public var doubleSpacePeriod = true
    public var autocorrect = true
    /// Use the person's own list of typo fixes. Only does anything when that list has pairs in it.
    public var personalCorrections = true
    public var showsNumberRow = false
    public var showsPreviewStrip = true
    /// A large copy of the pressed key, drawn above the finger.
    public var showsKeyPopup = true
    /// With VoiceOver on, hands touches straight to the keys so typing and swiping work as with
    /// VoiceOver off. The keyboard's own speech then says the keys.
    public var directTouchWithVoiceOver = false
    /// When a second finger touches the keys, nothing types until every finger lifts, so Zoom gestures
    /// and a resting hand don't press keys. Off lets two thumbs overlap while typing fast.
    public var ignoresMultipleFingers = true
    /// Share of the screen's height, from 0.25 to 0.5.
    public var heightFraction = 0.4
    /// The emoji keyboard's own height, as a share of the screen's height, from 0.25 to 0.6.
    public var emojiKeyboardHeightFraction = 0.4
    /// Emoji size on the emoji page.
    public var emojiSize = 44.0
    /// Emoji size in the search results, smaller so more of them show above the search keys.
    public var emojiSearchSize = 32.0
    /// Height of the emoji keyboard's bottom row (search, globe, categories, delete) in points. 0 follows the
    /// letters keyboard's bottom row, which is how it always was. Otherwise from 44 to 120.
    public var emojiCategoryBarHeight = 0.0
    public static let emojiCategoryBarHeightRange = 44.0...120.0
    public var deleteRepeatDelay = 0.5
    public var deleteRepeatInterval = 0.12
    /// How long delete is held, counted from the first touch, before it deletes a word at a time.
    public var deleteFastDelay = 2.0
    /// How long the More key is held before it says the last word, in seconds.
    public var speakLastWordDelay = 0.25
    /// How long the 123 key on the letters page is held before it opens the saved text page, in seconds.
    public var savedTextHoldDelay = 0.4
    public var keySounds = false
    public var haptics = false
    /// A short sound, different from the key clicks, when autocorrect or a personal typo fix changes a word.
    public var correctionSound = false
    /// How loud the correction sound is, 0.1 to 1, and its pitch in steps up or down from the usual.
    public var correctionSoundVolume = 0.8
    public var correctionSoundPitch = 0.0

    public init() {}

    /// Typing on touch leaves no time to tell a tap from a swipe.
    /// The layout of a page for the chosen arrangement.
    public func layout(for page: KeyboardPage) -> KeyboardLayout? {
        KeyboardLayout.layout(for: page, arrangement: arrangement, custom: customLayouts)
    }

    public var allowsSwipe: Bool { swipeTyping && !typesOnTouch }
}

/// The typeface of the suggestion buttons.
public enum SuggestionFont: String, Codable, Hashable, Sendable, CaseIterable {
    case system, rounded, serif, monospaced
}

/// Word suggestions in the preview strip. Off until the person turns them on.
public struct SuggestionSettings: Codable, Hashable, Sendable {
    public static let counts = 1...3
    public static let sizeRange = 14.0...48.0
    /// Text can't be taller than this share of the button, so it never clips.
    public static let heightShare = 0.8

    public var enabled = false
    /// How many words show: 1, 2 or 3. Fewer means each button is wider and its text larger.
    public var count = 3
    public var textSize = 28.0
    public var font = SuggestionFont.system
    public var bold = false
    /// Nil follows the theme's key text colour.
    public var textColor: RGBAColor?
    /// Nil follows the theme's key colour.
    public var backgroundColor: RGBAColor?
    /// After a space, offer likely next words.
    public var suggestsNextWords = true

    public init() {}

    /// Reads what is there. A file saved by an older version without a field gets the standard value.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let standard = SuggestionSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? standard.enabled
        count = try c.decodeIfPresent(Int.self, forKey: .count) ?? standard.count
        textSize = try c.decodeIfPresent(Double.self, forKey: .textSize) ?? standard.textSize
        font = try c.decodeIfPresent(SuggestionFont.self, forKey: .font) ?? standard.font
        bold = try c.decodeIfPresent(Bool.self, forKey: .bold) ?? standard.bold
        textColor = try c.decodeIfPresent(RGBAColor.self, forKey: .textColor)
        backgroundColor = try c.decodeIfPresent(RGBAColor.self, forKey: .backgroundColor)
        suggestsNextWords = try c.decodeIfPresent(Bool.self, forKey: .suggestsNextWords) ?? standard.suggestsNextWords
    }

    /// Count and size inside their limits. A damaged file never gives a size that can't be used.
    public var clamped: SuggestionSettings {
        var copy = self
        copy.count = min(max(count, Self.counts.lowerBound), Self.counts.upperBound)
        let size = textSize.isFinite ? textSize : 28
        copy.textSize = min(max(size, Self.sizeRange.lowerBound), Self.sizeRange.upperBound)
        return copy
    }

    /// Fewer words get bigger text, as each button is wider.
    public var sizeMultiplier: Double {
        switch clamped.count {
        case 1: 1.25
        case 2: 1.1
        default: 1
        }
    }

    /// Points for the text in a button `buttonHeight` tall.
    public func fontSize(buttonHeight: Double) -> Double {
        let wanted = clamped.textSize * sizeMultiplier
        return max(min(wanted, buttonHeight * Self.heightShare), 12)
    }

    /// Bold Text in iOS makes the text bold, as it does for the keys.
    public func usesBold(systemBoldText: Bool) -> Bool { bold || systemBoldText }
}

/// Everything the app saves and the keyboard reads.
public struct KeyboardSettings: Codable, Hashable, Sendable {
    public var themes: [Theme]
    public var activeThemeID: UUID
    /// Used when the device is in dark mode. Nil uses the active theme all the time.
    public var darkThemeID: UUID?
    public var typing: TypingSettings
    public var speech: SpeechSettings
    public var favoriteEmoji: FavoriteEmoji
    public var savedText: [SavedText]
    public var suggestions: SuggestionSettings

    public init(themes: [Theme] = Theme.starters, activeThemeID: UUID? = nil,
                typing: TypingSettings = TypingSettings(), speech: SpeechSettings = SpeechSettings(),
                favoriteEmoji: FavoriteEmoji = FavoriteEmoji(), savedText: [SavedText] = [],
                suggestions: SuggestionSettings = SuggestionSettings()) {
        let themes = themes.isEmpty ? Theme.starters : themes
        self.themes = themes
        self.activeThemeID = activeThemeID ?? themes[0].id
        self.typing = typing
        self.speech = speech
        self.favoriteEmoji = favoriteEmoji
        self.savedText = savedText
        self.suggestions = suggestions
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themes = try c.decode([Theme].self, forKey: .themes)
        activeThemeID = try c.decode(UUID.self, forKey: .activeThemeID)
        darkThemeID = try c.decodeIfPresent(UUID.self, forKey: .darkThemeID)
        typing = try c.decode(TypingSettings.self, forKey: .typing)
        speech = try c.decode(SpeechSettings.self, forKey: .speech)
        favoriteEmoji = try c.decode(FavoriteEmoji.self, forKey: .favoriteEmoji)
        savedText = try c.decode([SavedText].self, forKey: .savedText)
        suggestions = try c.decodeIfPresent(SuggestionSettings.self, forKey: .suggestions) ?? SuggestionSettings()
    }

    public var activeTheme: Theme {
        themes.first { $0.id == activeThemeID } ?? themes.first ?? Theme.starters[0]
    }

    public func theme(isDark: Bool) -> Theme {
        guard isDark, let darkThemeID else { return activeTheme }
        return themes.first { $0.id == darkThemeID } ?? activeTheme
    }

    /// Reads saved settings. Anything a newer version added gets its standard value, so an
    /// update never throws away older settings.
    public static func decoded(from data: Data) throws -> KeyboardSettings {
        let standard = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings()))
        let saved = movingKeyLookIntoThemes(try JSONSerialization.jsonObject(with: data), standard: standard)
        let merged = try JSONSerialization.data(withJSONObject: merge(saved, over: standard))
        return try JSONDecoder().decode(KeyboardSettings.self, from: merged)
    }

    /// Key spacing and bubble size used to be typing settings shared by every theme. Files from then
    /// copy the person's values into every theme that has none of its own, so nothing they see changes.
    private static func movingKeyLookIntoThemes(_ saved: Any, standard: Any) -> Any {
        guard var root = saved as? [String: Any], let typing = root["typing"] as? [String: Any] else { return saved }
        var legacy: [String: Any] = [:]
        if let spacing = typing["keySpacing"] as? NSNumber { legacy["keySpacing"] = spacing }
        if let size = typing["keyPopupSize"] as? String { legacy["bubbleSize"] = size }
        guard !legacy.isEmpty else { return saved }
        if let themes = root["themes"] as? [[String: Any]] {
            root["themes"] = themes.map { $0.merging(legacy) { own, _ in own } }
        } else if let themes = (standard as? [String: Any])?["themes"] as? [[String: Any]] {
            // No themes saved, so the starting ones are used, with the person's old values.
            root["themes"] = themes.map { $0.merging(legacy) { _, old in old } }
        }
        return root
    }

    private static func merge(_ saved: Any, over standard: Any) -> Any {
        guard let saved = saved as? [String: Any], let standard = standard as? [String: Any] else { return saved }
        return standard.merging(saved) { merge($1, over: $0) }
    }
}

/// Reads and writes settings as one file, so the keyboard never sees half a change.
public struct SettingsStore: Sendable {
    public static let appGroup = "group.com.jonathansieswerda.accessiblekeyboard"
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Nil when the app group isn't available to this build.
    public static func shared() -> SettingsStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            .map { SettingsStore(fileURL: $0.appendingPathComponent("settings.json")) }
    }

    /// Nil when nothing has been saved yet. Throws when a saved file can't be read.
    public func load() throws -> KeyboardSettings? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return try KeyboardSettings.decoded(from: Data(contentsOf: fileURL))
    }

    public func save(_ settings: KeyboardSettings) throws {
        try JSONEncoder().encode(settings).write(to: fileURL, options: .atomic)
    }
}
