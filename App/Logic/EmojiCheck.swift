import Foundation

enum EmojiCheck {
    /// One emoji, such as 😀, ❤️ or 👍🏽. Plain digits and letters don't count.
    static func isSingleEmoji(_ text: String) -> Bool {
        guard text.count == 1, let first = text.unicodeScalars.first else { return false }
        let scalars = text.unicodeScalars
        return first.properties.isEmoji && (first.properties.isEmojiPresentation || scalars.count > 1)
    }

    /// A plain sentence about what is wrong, or nil when the text is fine.
    static func problem(with text: String) -> String? {
        if text.isEmpty { return nil }
        if text.count > 1 { return "Use one emoji only." }
        if !isSingleEmoji(text) { return "That isn't an emoji. Use the emoji keyboard." }
        return nil
    }
}
