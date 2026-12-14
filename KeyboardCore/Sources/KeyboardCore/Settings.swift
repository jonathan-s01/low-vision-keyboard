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

/// Ten emoji in an order that only the person changes.
public struct FavoriteEmoji: Codable, Hashable, Sendable {
    public static let capacity = 10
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

    /// `destination` is the item's final index.
    public mutating func move(from source: Int, to destination: Int) {
        guard emoji.indices.contains(source), emoji.indices.contains(destination) else { return }
        emoji.insert(emoji.remove(at: source), at: destination)
    }
}

public struct TypingSettings: Codable, Hashable, Sendable {
    public enum LabelCase: String, Codable, Hashable, Sendable { case alwaysCapitals, followsShift }

    public var labelCase = LabelCase.alwaysCapitals
    public var typesOnTouch = false
    public var swipeTyping = true
    public var swipeTrailWidth = 8.0
    /// How long a finger rests before sliding finds keys instead of swiping a word.
    public var restDelay = 0.35
    public var deleteRemovesSwipedWord = true
    public var automaticCapitals = true
    public var doubleSpacePeriod = true
    public var autocorrect = false
    public var showsNumberRow = false
    public var showsPreviewStrip = true
    /// Share of the screen's height, from 0.25 to 0.5.
    public var heightFraction = 0.4
    public var keySpacing = 4.0
    public var emojiSize = 44.0
    public var deleteRepeatDelay = 0.5
    public var deleteRepeatInterval = 0.12
    public var keySounds = false
    public var haptics = false

    public init() {}

    /// Typing on touch leaves no time to tell a tap from a swipe.
    public var allowsSwipe: Bool { swipeTyping && !typesOnTouch }
}

/// Everything the app saves and the keyboard reads.
public struct KeyboardSettings: Codable, Hashable, Sendable {
    public var themes: [Theme]
    public var activeThemeID: UUID
    public var typing: TypingSettings
    public var speech: SpeechSettings
    public var favoriteEmoji: FavoriteEmoji
    public var savedText: [SavedText]

    public init(themes: [Theme] = Theme.starters, activeThemeID: UUID? = nil,
                typing: TypingSettings = TypingSettings(), speech: SpeechSettings = SpeechSettings(),
                favoriteEmoji: FavoriteEmoji = FavoriteEmoji(), savedText: [SavedText] = []) {
        let themes = themes.isEmpty ? Theme.starters : themes
        self.themes = themes
        self.activeThemeID = activeThemeID ?? themes[0].id
        self.typing = typing
        self.speech = speech
        self.favoriteEmoji = favoriteEmoji
        self.savedText = savedText
    }

    public var activeTheme: Theme {
        themes.first { $0.id == activeThemeID } ?? themes.first ?? Theme.starters[0]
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
        return try JSONDecoder().decode(KeyboardSettings.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ settings: KeyboardSettings) throws {
        try JSONEncoder().encode(settings).write(to: fileURL, options: .atomic)
    }
}
