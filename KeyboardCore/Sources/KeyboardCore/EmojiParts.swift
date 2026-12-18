import Foundation

/// The parts of the separate emoji keyboard that a theme can style. Each is a pseudo-key with a stable id,
/// so the theme editor's key picker, rules and preview work on them like on keys. Individual emoji are not
/// styleable. Saved themes refer to these ids, so never rename one.
///
/// The ids, with what each style does and what it falls back to when a theme has no rule for it:
/// - `emoji.cell`: every emoji cell that is not a favourite or recent one. Falls back to the theme's base style.
/// - `emoji.favourite`: the favourites block. Falls back to `emoji.cell`.
/// - `emoji.recent`: the recent block. Falls back to `emoji.cell`.
/// - `emoji.heading`: the section headings. Text colour, weight and size, and a fill if the rule sets one.
///   Falls back to the base text colour in bold with no fill.
/// - `emoji.search`: the search button. Falls back to the delete key's style.
/// - `emoji.categoryBar`: the strip behind the category buttons. Falls back to no fill.
/// - `emoji.category`: the category buttons. Falls back to the delete key's style.
/// - `emoji.categorySelected`: the button of the category on screen. Falls back to `emoji.category`.
/// - `backspace` and `nextKeyboard` (delete and the globe) are the normal key ids and are shared with the
///   other keyboards' pages.
///
/// Only rules that name these keys (`KeySelector.keys`) reach them. Row, column, category and "all keys"
/// rules were written for the letter keys, so they never change the emoji keyboard.
public enum EmojiPart: String, CaseIterable, Hashable, Sendable {
    case favourite = "emoji.favourite"
    case recent = "emoji.recent"
    case cell = "emoji.cell"
    case heading = "emoji.heading"
    case search = "emoji.search"
    case categoryBar = "emoji.categoryBar"
    case category = "emoji.category"
    case categorySelected = "emoji.categorySelected"

    public var id: String { rawValue }

    /// What VoiceOver says for the part in the theme editor.
    public var spokenName: String {
        switch self {
        case .favourite: "favourite emoji"
        case .recent: "recent emoji"
        case .cell: "other emoji"
        case .heading: "section headings"
        case .search: "search button"
        case .categoryBar: "category bar background"
        case .category: "category buttons"
        case .categorySelected: "selected category button"
        }
    }

    /// What the preview mock shows on the part.
    public var label: String {
        switch self {
        case .favourite: "😀"
        case .recent: "🕘"
        case .cell: "🙂"
        case .heading: "Heading"
        case .search: "🔍"
        case .categoryBar: "Bar"
        case .category: "🐶"
        case .categorySelected: "🍎"
        }
    }

    /// The ids that make up the emoji page in the theme editor, with delete and the globe.
    public static var allIDs: Set<String> { Set(allCases.map(\.id)).union(["backspace", "nextKeyboard"]) }

    public init?(keyID: String) { self.init(rawValue: keyID) }
}

extension KeyboardLayout {
    /// A mock of the emoji keyboard for the theme editor: one pseudo-key for each themable part.
    /// The emoji keyboard draws its own page, so this layout is only for picking and previewing.
    public static let emojiKeyboard = KeyboardLayout(page: .emoji, rows: [
        [part(.heading, width: 3)],
        [part(.favourite), part(.recent), part(.cell)],
        [part(.category), part(.categorySelected), part(.categoryBar, width: 2)],
        [part(.search),
         Key(id: "nextKeyboard", label: "🌐", spokenName: "next keyboard", action: .nextKeyboard,
             category: .action, width: 1),
         Key(id: "backspace", label: "⌫", spokenName: "delete", action: .backspace, category: .action, width: 1)],
    ])

    private static func part(_ part: EmojiPart, width: Double = 1) -> Key {
        Key(id: part.id, label: part.label, spokenName: part.spokenName, action: .page(.emoji),
            category: .action, width: width)
    }
}

extension Theme {
    /// The rules that name this emoji part, merged in order. Nil when none do.
    public func emojiOverride(for part: EmojiPart) -> KeyStyle? {
        var result: KeyStyle?
        for rule in rules {
            guard case .keys(let ids) = rule.selector, ids.contains(part.id) else { continue }
            let old = result ?? KeyStyle()
            let new = rule.style
            result = KeyStyle(background: new.background ?? old.background,
                              border: new.border ?? old.border,
                              borderWidth: new.borderWidth ?? old.borderWidth,
                              text: new.text ?? old.text,
                              fontWeight: new.fontWeight ?? old.fontWeight,
                              fontScale: new.fontScale ?? old.fontScale,
                              cornerRadius: new.cornerRadius ?? old.cornerRadius,
                              bubbleBackground: new.bubbleBackground ?? old.bubbleBackground,
                              bubbleBorder: new.bubbleBorder ?? old.bubbleBorder,
                              bubbleText: new.bubbleText ?? old.bubbleText,
                              bubbleScale: new.bubbleScale ?? old.bubbleScale)
        }
        return result
    }

    /// How the emoji keyboard draws a part: its fallback, then the rules that name it.
    public func style(forEmojiPart part: EmojiPart) -> ResolvedKeyStyle {
        let fallback: ResolvedKeyStyle
        switch part {
        case .cell:
            fallback = base
        case .favourite, .recent:
            fallback = style(forEmojiPart: .cell)
        case .heading:
            var heading = base
            heading.background = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)
            heading.borderWidth = 0
            heading.fontWeight = .bold
            heading.fontScale = 1
            fallback = heading
        case .categoryBar:
            var bar = base
            bar.background = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)
            bar.borderWidth = 0
            fallback = bar
        case .search, .category:
            fallback = deleteKeyStyle
        case .categorySelected:
            fallback = style(forEmojiPart: .category)
        }
        guard let override = emojiOverride(for: part) else { return fallback }
        return fallback.applying(override)
    }

    private var deleteKeyStyle: ResolvedKeyStyle {
        let letters = KeyboardLayout.letters
        guard let position = letters.position(of: "backspace") else { return base }
        return style(for: letters.rows[position.row][position.column], at: position)
    }
}
