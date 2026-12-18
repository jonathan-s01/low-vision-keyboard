import Foundation
import KeyboardCore

/// A key, the page it is on and where themes see it.
struct KeyEntry: Hashable {
    let page: KeyboardPage
    let key: Key
    let position: KeyPosition
}

/// The typing settings that change which keys exist.
struct KeyContext: Hashable {
    var showsNumberRow = false
    var arrangement = LetterArrangement.qwerty
    var customLayouts = CustomLayouts()

    init(showsNumberRow: Bool = false, arrangement: LetterArrangement = .qwerty,
         customLayouts: CustomLayouts = CustomLayouts()) {
        self.showsNumberRow = showsNumberRow
        self.arrangement = arrangement
        self.customLayouts = customLayouts
    }

    init(_ typing: TypingSettings) {
        self.init(showsNumberRow: typing.showsNumberRow, arrangement: typing.arrangement,
                  customLayouts: typing.customLayouts)
    }
}

extension KeyboardPage {
    var displayName: String {
        switch self {
        case .letters: "Letters"
        case .numbers: "Numbers"
        case .symbols: "Symbols"
        case .emoji: "Emoji keyboard"
        case .savedText: "Saved text"
        case .tools: "Tools"
        }
    }
}

extension KeyFontWeight {
    var displayName: String {
        switch self {
        case .regular: "Regular"
        case .medium: "Medium"
        case .semibold: "Semi-bold"
        case .bold: "Bold"
        case .heavy: "Heavy"
        case .black: "Black"
        }
    }
}

extension KeyPopupSize {
    var displayName: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        case .huge: "Huge"
        }
    }
}

extension LetterArrangement {
    var displayName: String {
        switch self {
        case .qwerty: "QWERTY"
        case .wide: "Wide keys, A to Z"
        case .custom: "Custom"
        }
    }
}

/// Lists the keys a theme can style.
enum KeyCatalog {
    static let pages: [KeyboardPage] = [.letters, .numbers, .symbols, .emoji]

    /// The emoji keyboard parts that have no readable text, so the contrast and findability checks skip them.
    /// The heading has no key shape of its own, so only its text is checked.
    static let noContrastCheck: Set<String> = [EmojiPart.categoryBar.id]
    static let noFindabilityCheck: Set<String> = [EmojiPart.categoryBar.id, EmojiPart.heading.id]

    static func layout(page: KeyboardPage, context: KeyContext) -> KeyboardLayout? {
        if page == .emoji { return .emojiKeyboard }
        return KeyboardLayout.layout(for: page, arrangement: context.arrangement, custom: context.customLayouts)
    }

    static func entries(page: KeyboardPage, context: KeyContext) -> [KeyEntry] {
        guard let layout = layout(page: page, context: context) else { return [] }
        var result: [KeyEntry] = []
        if context.showsNumberRow, page == .letters {
            for (column, key) in KeyboardLayout.numbers.rows[0].enumerated() {
                result.append(KeyEntry(page: page, key: key,
                                       position: KeyPosition(row: KeyboardGeometry.numberRowIndex, column: column)))
            }
        }
        for (row, keys) in layout.rows.enumerated() {
            for (column, key) in keys.enumerated() {
                result.append(KeyEntry(page: page, key: key, position: KeyPosition(row: row, column: column)))
            }
        }
        return result
    }

    static func all(context: KeyContext) -> [KeyEntry] {
        pages.flatMap { entries(page: $0, context: context) }
    }

    /// Rows on one page, not counting the number row.
    static func rowCount(page: KeyboardPage, context: KeyContext) -> Int {
        layout(page: page, context: context)?.rows.count ?? 0
    }

    static func columnCount(page: KeyboardPage, context: KeyContext) -> Int {
        layout(page: page, context: context)?.columnCount ?? 0
    }
}
