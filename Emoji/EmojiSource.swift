import Foundation
import KeyboardCore

/// Loads the emoji list away from the main thread. On failure the result is empty,
/// and the page shows only the favourites.
enum EmojiSource {
    static func load(completion: @escaping @MainActor @Sendable ([EmojiSection]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let sections = categories()
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(sections) } }
        }
    }

    static func categories() -> [EmojiSection] {
        guard let catalog = try? EmojiCatalog.bundled() else { return [] }
        return catalog.categories.map { category in
            EmojiSection(title: category.name, icon: category.icon, items: category.emoji.map {
                EmojiItem(text: $0.character, name: $0.name, skinTones: $0.skinTones)
            })
        }
    }
}
