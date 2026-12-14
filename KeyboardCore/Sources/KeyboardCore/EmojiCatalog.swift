import CoreText
import Foundation

public struct Emoji: Hashable, Sendable, Identifiable {
    public let character: String
    public let name: String
    /// Light to dark. Empty when the emoji has no skin tones.
    public let skinTones: [String]
    public var id: String { character }
}

/// Unicode's own categories, in Unicode's recommended order.
public struct EmojiCategory: Hashable, Sendable, Identifiable {
    public let name: String
    public let emoji: [Emoji]
    public var id: String { name }
    /// A picture for the category's button.
    public var icon: String { emoji.first?.character ?? "" }
}

public struct EmojiCatalog: Sendable {
    public let categories: [EmojiCategory]

    /// Reads the bundled list and leaves out emoji this device can't draw yet.
    /// Takes a moment, so call it away from the main thread.
    public static func bundled() throws -> EmojiCatalog {
        guard let url = Bundle.module.url(forResource: "emoji", withExtension: "txt") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return EmojiCatalog(text: try String(contentsOf: url, encoding: .utf8), isSupported: canDraw)
    }

    init(text: String, isSupported: (String) -> Bool) {
        var order: [String] = []
        var groups: [String: [Emoji]] = [:]
        for line in text.split(separator: "\n") {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 5, isSupported(fields[2]) else { continue }
            if groups[fields[0]] == nil { order.append(fields[0]) }
            groups[fields[0], default: []].append(
                Emoji(character: fields[2], name: fields[3], skinTones: fields[4].split(separator: " ").map(String.init)))
        }
        categories = order.map { EmojiCategory(name: $0, emoji: groups[$0] ?? []) }
    }

    /// The spoken name of any listed emoji, including skin tone versions.
    public func name(of character: String) -> String? {
        for category in categories {
            for emoji in category.emoji {
                if emoji.character == character || emoji.skinTones.contains(character) { return emoji.name }
            }
        }
        return nil
    }

    /// An emoji the system font can draw is exactly one glyph. New ones fall apart or turn into a box.
    static func canDraw(_ character: String) -> Bool {
        let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 20, nil)
        let text = NSAttributedString(string: character,
                                      attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(text)) as? [CTRun] ?? []
        guard runs.count == 1, CTRunGetGlyphCount(runs[0]) == 1 else { return false }
        var glyph = CGGlyph()
        CTRunGetGlyphs(runs[0], CFRange(location: 0, length: 1), &glyph)
        return glyph != 0
    }
}
