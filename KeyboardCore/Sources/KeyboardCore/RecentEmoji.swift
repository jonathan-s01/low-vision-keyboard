import Foundation

/// The emoji used most recently, newest first. It never touches the favourites.
public struct RecentEmoji: Codable, Hashable, Sendable {
    public static let capacity = 24
    public private(set) var emoji: [String]

    public init(_ emoji: [String] = []) {
        self.emoji = []
        for item in emoji.reversed() { use(item) }
    }

    /// Moves an emoji to the front, or adds it. The oldest drops off when the list is full.
    public mutating func use(_ item: String) {
        guard !item.isEmpty else { return }
        emoji.removeAll { $0 == item }
        emoji.insert(item, at: 0)
        if emoji.count > Self.capacity { emoji.removeLast(emoji.count - Self.capacity) }
    }

    public mutating func clear() { emoji = [] }
}

/// Keeps recents in a small file in the shared container, written only with Full Access.
/// Without it, recents last until the keyboard closes.
public struct RecentEmojiStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// Nil when the app group isn't available to this build.
    public static func shared() -> RecentEmojiStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            .map { RecentEmojiStore(fileURL: $0.appendingPathComponent("recent-emoji.json")) }
    }

    /// Empty when nothing is saved or the file can't be read.
    public func load() -> RecentEmoji {
        guard let data = try? Data(contentsOf: fileURL),
              let recents = try? JSONDecoder().decode(RecentEmoji.self, from: data) else { return RecentEmoji() }
        return recents
    }

    public func save(_ recents: RecentEmoji) throws {
        try JSONEncoder().encode(recents).write(to: fileURL, options: .atomic)
    }
}
