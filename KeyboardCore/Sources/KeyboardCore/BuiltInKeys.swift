import Foundation

/// The action keys a person can add to a custom page. Each makes the same key the standard
/// layouts use, with the same id, label and spoken name.
public enum BuiltInKey: String, Codable, Hashable, Sendable, CaseIterable {
    case shift, delete, space, returnKey, nextKeyboard
    case numbersPage, lettersPage, symbolsPage, tools, savedText

    public var title: String {
        switch self {
        case .shift: "Shift"
        case .delete: "Delete"
        case .space: "Space"
        case .returnKey: "Return"
        case .nextKeyboard: "Globe, next keyboard"
        case .numbersPage: "123, numbers page"
        case .lettersPage: "ABC, letters page"
        case .symbolsPage: "#+=, symbols page"
        case .tools: "More, tools page"
        case .savedText: "Saved text page"
        }
    }

    public var key: Key {
        switch self {
        case .shift:
            Key(id: "shift", label: "⇧", spokenName: "shift", action: .shift, category: .action, width: 1.5)
        case .delete:
            Key(id: "backspace", label: "⌫", spokenName: "delete", action: .backspace, category: .action, width: 1.5)
        case .space:
            Key(id: "space", label: "space", spokenName: "space", action: .space, category: .space, width: 4.5)
        case .returnKey:
            Key(id: "return", label: "⏎", spokenName: "return", action: .returnKey, category: .action, width: 1.5)
        case .nextKeyboard:
            Key(id: "nextKeyboard", label: "🌐", spokenName: "next keyboard", action: .nextKeyboard,
                category: .action, width: 1.25)
        case .numbersPage:
            Key(id: "page.numbers", label: "123", spokenName: "numbers", action: .page(.numbers),
                category: .action, width: 1.5)
        case .lettersPage:
            Key(id: "page.letters", label: "ABC", spokenName: "letters", action: .page(.letters),
                category: .action, width: 1.5)
        case .symbolsPage:
            Key(id: "page.symbols", label: "#+=", spokenName: "more symbols", action: .page(.symbols),
                category: .action, width: 1.5)
        case .tools:
            Key(id: "page.tools", label: KeyboardLayout.moreLabel, spokenName: "more", action: .page(.tools),
                category: .action, width: 1.25)
        case .savedText:
            Key(id: "page.savedText", label: "Saved", spokenName: "saved text", action: .page(.savedText),
                category: .action, width: 1.5)
        }
    }
}

/// What a person can add to a row.
public enum NewKeyKind: Hashable, Sendable {
    /// Any text of one to four characters. A spoken name of nil or empty uses the standard one.
    case character(text: String, spokenName: String?)
    case builtIn(BuiltInKey)
    /// Another copy of a key that is already on a page.
    case copy(of: Key)
}

extension Key {
    /// A copy with some things changed. The id never changes, so themes keep matching it.
    public func changing(label: String? = nil, spokenName: String? = nil, width: Double? = nil) -> Key {
        Key(id: id, label: label ?? self.label, spokenName: spokenName ?? self.spokenName, action: action,
            category: category, width: width ?? self.width)
    }

    /// A character key whose text changed. Label, spoken name and group follow the text.
    public func changingText(to text: String, spokenName: String? = nil) -> Key? {
        guard let made = LayoutRules.characterKey(id: id, text: text, spokenName: spokenName, width: width) else {
            return nil
        }
        return made
    }
}
