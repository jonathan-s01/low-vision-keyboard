import Foundation

struct EmojiItem: Hashable {
    let text: String
    let name: String
    /// Light to dark. Empty when the emoji has none.
    var skinTones: [String] = []

    var takesSkinTone: Bool { !skinTones.isEmpty }
    /// The emoji itself, then its skin tones.
    var variants: [String] { [text] + skinTones }
}

struct EmojiSection: Hashable {
    let title: String
    let icon: String
    let items: [EmojiItem]
}

enum EmojiRules {
    static let favouritesTitle = "Favourites"
    static let skinToneNames = ["default", "light", "medium light", "medium", "medium dark", "dark"]

    /// The favourites come first in their saved order, then every category.
    static func sections(favourites: [String], categories: [EmojiSection]) -> [EmojiSection] {
        var sections: [EmojiSection] = []
        if !favourites.isEmpty {
            let known = Dictionary(categories.flatMap(\.items).map { ($0.text, $0) },
                                   uniquingKeysWith: { first, _ in first })
            let items = favourites.map {
                known[$0] ?? EmojiItem(text: $0, name: fallbackName(for: $0))
            }
            sections.append(EmojiSection(title: favouritesTitle, icon: "★", items: items))
        }
        return sections + categories
    }

    /// Every typed word must match the start of a word in the name: "thu up" finds "thumbs up".
    static func matches(query: String, name: String) -> Bool {
        let typed = words(in: query)
        guard !typed.isEmpty else { return false }
        let nameWords = words(in: name)
        return typed.allSatisfy { word in nameWords.contains { $0.hasPrefix(word) } }
    }

    /// Matching emoji in list order, without repeats.
    static func results(query: String, in sections: [EmojiSection], limit: Int = 150) -> [EmojiItem] {
        var seen: Set<String> = []
        var found: [EmojiItem] = []
        for item in sections.flatMap(\.items) where matches(query: query, name: item.name) {
            if seen.insert(item.text).inserted { found.append(item) }
            if found.count >= limit { break }
        }
        return found
    }

    private static func words(in text: String) -> [String] {
        text.lowercased().split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }

    /// The first scalar's Unicode name in lower case, for emoji the list doesn't know.
    static func fallbackName(for emoji: String) -> String {
        let scalar = emoji.unicodeScalars.first { $0.value != 0xFE0F && $0.value != 0x200D }
        return scalar?.properties.name?.lowercased() ?? "emoji"
    }
}
