import Foundation

public enum KeyAction: Codable, Hashable, Sendable {
    case character(String)
    case space
    case backspace
    case returnKey
    case shift
    case page(KeyboardPage)
    case nextKeyboard
}

public enum KeyboardPage: String, Codable, Hashable, Sendable, CaseIterable {
    case letters, numbers, symbols, emoji, savedText, tools
}

public enum LetterArrangement: String, Codable, Hashable, Sendable, CaseIterable {
    case qwerty
    /// Six letters per row in alphabetical order, so each key is much wider.
    case wide
    /// Keys chosen by the person: `TypingSettings.customLayouts`.
    case custom
}

/// Groups a person can style in one step.
public enum KeyCategory: String, Codable, Hashable, Sendable, CaseIterable {
    case vowel, consonant, number, punctuation, action, space
}

public struct Key: Codable, Hashable, Sendable, Identifiable {
    /// Stable across launches because saved themes refer to it.
    public let id: String
    public let label: String
    public let spokenName: String
    public let action: KeyAction
    public let category: KeyCategory
    /// Relative width. A letter key is 1.
    public let width: Double
    /// A state, not part of the layout: true for the return key while the text field wants an action
    /// (Go, Search, Send, Done and so on). The keyboard sets it when it draws, and the style rule
    /// `KeySelector.actionReturn` matches it.
    public var wantsAction = false

    private enum CodingKeys: String, CodingKey {
        case id, label, spokenName, action, category, width
    }

    public init(id: String, label: String, spokenName: String, action: KeyAction,
                category: KeyCategory, width: Double = 1) {
        self.id = id
        self.label = label
        self.spokenName = spokenName
        self.action = action
        self.category = category
        self.width = width
    }
}

/// Where a key sits. Both values start at 0 from the top left.
public struct KeyPosition: Hashable, Sendable {
    public let row: Int
    public let column: Int
    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

public struct KeyboardLayout: Hashable, Sendable {
    public let page: KeyboardPage
    public let rows: [[Key]]

    public init(page: KeyboardPage, rows: [[Key]]) {
        self.page = page
        self.rows = rows
    }

    public var columnCount: Int { rows.map(\.count).max() ?? 0 }

    public func position(of keyID: String) -> KeyPosition? {
        for (row, keys) in rows.enumerated() {
            if let column = keys.firstIndex(where: { $0.id == keyID }) {
                return KeyPosition(row: row, column: column)
            }
        }
        return nil
    }
}
