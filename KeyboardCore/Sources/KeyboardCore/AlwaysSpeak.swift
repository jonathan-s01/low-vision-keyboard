import Foundation

/// Keys the person wants spoken even when speaking every character is off.
///
/// They are stored as ordinary key selectors, the same ones themes use, so a group is a category
/// and a single key is its id. Older settings files have no list and load as empty.
public enum AlwaysSpeakGroup: String, CaseIterable, Hashable, Sendable {
    case numbers, symbols, space, returnKey, delete

    public var selector: KeySelector {
        switch self {
        case .numbers: .category(.number)
        case .symbols: .category(.punctuation)
        case .space: .category(.space)
        case .returnKey: .keys(["return"])
        case .delete: .keys(["backspace"])
        }
    }

    public var title: String {
        switch self {
        case .numbers: "Numbers"
        case .symbols: "Symbols and punctuation"
        case .space: "Space"
        case .returnKey: "Return"
        case .delete: "Delete"
        }
    }

    public var detail: String {
        switch self {
        case .numbers: "The digits 0 to 9."
        case .symbols: "Full stop, comma, question mark and every other symbol."
        case .space: "Said as \"space\", or the word you finished."
        case .returnKey: "Said as \"new line\"."
        case .delete: "Says the letter or word that was deleted, in a lower voice."
        }
    }
}

extension SpeechSettings {
    public func isAlwaysSpeaking(_ group: AlwaysSpeakGroup) -> Bool {
        alwaysSpeak.contains(group.selector)
    }

    public mutating func setAlwaysSpeaking(_ group: AlwaysSpeakGroup, _ on: Bool) {
        alwaysSpeak.removeAll { $0 == group.selector }
        if on { alwaysSpeak.append(group.selector) }
    }

    private var groupSelectors: [KeySelector] { AlwaysSpeakGroup.allCases.map(\.selector) }

    /// Single keys chosen by hand, such as "@" or "q", in layout order, as one string.
    public var alwaysSpeakExtraKeys: String {
        get {
            var ids: Set<String> = []
            for selector in alwaysSpeak where !groupSelectors.contains(selector) {
                if case .keys(let chosen) = selector { ids.formUnion(chosen) }
            }
            return AlwaysSpeak.knownKeyIDs.filter(ids.contains).joined()
        }
        set {
            let ids = AlwaysSpeak.keyIDs(in: newValue)
            let groups = groupSelectors
            alwaysSpeak.removeAll { selector in
                if case .keys = selector { return !groups.contains(selector) }
                return false
            }
            if !ids.isEmpty { alwaysSpeak.append(.keys(ids)) }
        }
    }

    /// Whether the key is on the list, by group or by id.
    public func alwaysSpeaks(_ key: Key, at position: KeyPosition) -> Bool {
        alwaysSpeak.contains { $0.matches(key, at: position) }
    }

    /// For text the keyboard typed, such as "7", "?", " " or "\n".
    public func alwaysSpeaks(typed text: String) -> Bool {
        guard !alwaysSpeak.isEmpty, let entry = AlwaysSpeak.entry(forTyped: text) else { return false }
        return alwaysSpeaks(entry.key, at: entry.position)
    }

    /// For the delete key.
    public var alwaysSpeaksDelete: Bool {
        guard !alwaysSpeak.isEmpty, let entry = AlwaysSpeak.entry(forID: "backspace") else { return false }
        return alwaysSpeaks(entry.key, at: entry.position)
    }
}

public enum AlwaysSpeak {
    struct Entry {
        let key: Key
        let position: KeyPosition
    }

    /// Every key that can be chosen by hand, and where it sits on the first page that has it.
    private static let entries: [Entry] = {
        var result: [Entry] = []
        var seen: Set<String> = []
        for layout in [KeyboardLayout.letters, .numbers, .symbols] {
            for (row, keys) in layout.rows.enumerated() {
                for (column, key) in keys.enumerated() where seen.insert(key.id).inserted {
                    result.append(Entry(key: key, position: KeyPosition(row: row, column: column)))
                }
            }
        }
        return result
    }()

    static func entry(forID id: String) -> Entry? { entries.first { $0.key.id == id } }

    static func entry(forTyped text: String) -> Entry? {
        switch text {
        case " ": return entry(forID: "space")
        case "\n": return entry(forID: "return")
        default: return entry(forID: text.count == 1 ? text.lowercased() : text)
        }
    }

    /// Characters that make sense as single keys, in layout order.
    public static let knownKeyIDs: [String] = entries
        .filter { if case .character = $0.key.action { return true } else { return false } }
        .map(\.key.id)

    /// Turns what the person typed into key ids. Anything that isn't a key is dropped.
    public static func keyIDs(in text: String) -> Set<String> {
        var ids: Set<String> = []
        for character in text {
            let id = String(character).lowercased()
            if knownKeyIDs.contains(id) { ids.insert(id) }
        }
        return ids
    }
}
