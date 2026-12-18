import CoreGraphics
import Foundation
import KeyboardCore

/// Frames of the emoji keyboard's normal page. This keyboard has no return key and no space bar, so its
/// bottom row is its own, built from the letters page's bottom row frames (`PageKeyFrames`) so the keys
/// have the same size and height as the main keyboard's.
///
/// - Bottom row, left to right: Search (where 123 is on the letters page), the globe (only when iOS asks
///   for one, where it is on the letters page), the categories scrolling in the middle, and Delete in the
///   bottom right corner (where return is on the letters page).
/// - The favourites, recent emoji and categories scroll in one grid across the whole width above the
///   bottom row. Nothing else takes room beside it.
struct EmojiPageLayout: Equatable {
    var grid: CGRect = .zero
    var globe: CGRect = .zero
    var categories: CGRect = .zero
    var search: CGRect = .zero
    var delete: CGRect = .zero

    static let gap: CGFloat = 4

    /// - Parameter barHeight: the height of the bottom row in points, or 0 for the letters page's own bottom row.
    static func make(page: CGSize, frames: PageKeyFrames?, showsGlobe: Bool, barHeight: CGFloat = 0) -> EmojiPageLayout {
        var layout = EmojiPageLayout()
        guard page.width > 0, page.height > 0, let frames else {
            layout.grid = CGRect(origin: .zero, size: page)
            return layout
        }
        let gap = Self.gap
        // A chosen height keeps the bottom edge and grows or shrinks upwards. Never more than half the page.
        func sized(_ rect: CGRect) -> CGRect {
            guard barHeight > 0 else { return rect }
            let height = min(max(barHeight, 44), page.height / 2)
            return CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height)
        }
        let back = sized(frames.back)
        let returnKey = sized(frames.returnKey)
        let rowTop = min(barHeight > 0 ? back.minY : frames.bottomRow.minY, page.height)
        layout.grid = CGRect(x: 0, y: 0, width: page.width, height: max(rowTop, 0))
        layout.search = back
        layout.delete = returnKey
        // The globe keeps the place it has on the letters page, right after the first key.
        layout.globe = frames.nextKeyboard.map(sized)
            ?? CGRect(x: back.maxX + frames.spacing, y: back.minY, width: back.width, height: back.height)
        let start = (showsGlobe ? layout.globe.maxX : back.maxX) + gap
        let end = returnKey.minX - gap
        layout.categories = CGRect(x: start, y: back.minY, width: max(end - start, 0), height: back.height)
        return layout
    }

    /// The button size in the category bar: square as tall as the bottom row, never under 44 wide.
    static func categoryButtonWidth(rowHeight: CGFloat) -> CGFloat { max(rowHeight, 44) }

    /// The number of columns of emoji in the grid, and the width of one. Always at least one column.
    static func gridColumns(width: CGFloat, emojiSize: CGFloat) -> (count: Int, side: CGFloat) {
        let inset: CGFloat = 12
        let cell = max(emojiSize * 1.3, 44)
        let usable = max(width - inset, 20)
        let columns = max(Int((usable + gap) / (cell + gap)), 1)
        return (columns, max((usable - gap * CGFloat(columns - 1)) / CGFloat(columns), 20))
    }
}

/// The category bar's scrolling, kept apart from UIKit so it can be tested. The bar is a horizontal strip
/// that must never move up or down: a vertical offset hid the category symbols.
enum CategoryBarMath {
    static func contentSize(count: Int, buttonWidth: CGFloat, gap: CGFloat, height: CGFloat) -> CGSize {
        CGSize(width: CGFloat(count) * (buttonWidth + gap) + gap, height: height)
    }

    /// The offset to use: only sideways, and never past either end.
    static func clamped(_ offset: CGPoint, content: CGSize, bounds: CGSize) -> CGPoint {
        CGPoint(x: min(max(offset.x, 0), max(content.width - bounds.width, 0)), y: 0)
    }

    static func buttonFrames(count: Int, buttonWidth: CGFloat, gap: CGFloat, height: CGFloat) -> [CGRect] {
        (0..<count).map { CGRect(x: gap + CGFloat($0) * (buttonWidth + gap), y: 0, width: buttonWidth, height: height) }
    }
}

/// The keyboard that appears while searching. The search area grows the keyboard taller, and the letter
/// keys take the letters page's own frames, so Cancel (where ABC is on other keyboards), delete and Done
/// (where return is) stay where the finger expects them.
struct EmojiSearchLayout: Equatable {
    var top: CGRect = .zero
    /// The matching emoji, on the left two thirds of the top area.
    var results: CGRect = .zero
    /// The query, on the right third.
    var query: CGRect = .zero
    var keys: [PlacedKey] = []
    var cancel: CGRect = .zero
    var done: CGRect = .zero

    static let gap: CGFloat = 6
    static let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

    /// How much taller the keyboard gets while searching. At least a few rows of emoji, never more than
    /// the room the screen can spare.
    static func extraHeight(lettersHeight: CGFloat, currentHeight: CGFloat, screenHeight: CGFloat,
                            emojiSize: CGFloat) -> CGFloat {
        let wanted = max(lettersHeight * 0.6, max(emojiSize * 1.3, 44) * 3)
        let room = max(screenHeight * 0.62 - currentHeight, 0)
        return min(wanted, room)
    }

    static func make(page: CGSize, frames: PageKeyFrames?) -> EmojiSearchLayout {
        var layout = EmojiSearchLayout()
        guard page.width > 0, page.height > 0, let frames,
              let q = frames.all["q"] ?? frames.topKey else { return layout }
        let gap = Self.gap
        let topHeight = max(q.minY - frames.spacing / 2 - gap / 2, 0)
        layout.top = CGRect(x: 0, y: 0, width: page.width, height: topHeight)
        let split = (page.width * 2 / 3).rounded()
        layout.results = CGRect(x: 0, y: 0, width: split - gap / 2, height: topHeight)
        layout.query = CGRect(x: split + gap / 2, y: gap / 2, width: page.width - split - gap, height: max(topHeight - gap, 0))
        var placed: [PlacedKey] = []
        func letter(_ character: Character) -> Key {
            let text = String(character)
            return Key(id: text, label: text, spokenName: text, action: .character(text),
                       category: "aeiou".contains(character) ? .vowel : .consonant)
        }
        for (row, letters) in rows.enumerated() {
            for (column, character) in letters.enumerated() {
                guard let frame = frames.all[String(character)] else { continue }
                placed.append(PlacedKey(key: letter(character), position: KeyPosition(row: row, column: column), frame: frame))
            }
        }
        if let backspace = frames.all["backspace"] {
            placed.append(PlacedKey(key: Key(id: "backspace", label: "⌫", spokenName: "delete", action: .backspace,
                                             category: .action, width: 1.5),
                                    position: KeyPosition(row: 2, column: 7), frame: backspace))
        }
        // The bottom row: Cancel at ABC's frame, Done at return's, space between.
        let spacing = frames.spacing
        layout.cancel = frames.back
        layout.done = frames.returnKey
        let spaceStart = frames.back.maxX + spacing
        let spaceEnd = frames.returnKey.minX - spacing
        let space = CGRect(x: spaceStart, y: frames.back.minY, width: max(spaceEnd - spaceStart, 0), height: frames.back.height)
        placed.append(PlacedKey(key: Key(id: "cancel", label: "Cancel", spokenName: "cancel search", action: .page(.letters),
                                         category: .action, width: 1.5),
                                position: KeyPosition(row: 3, column: 0), frame: frames.back))
        placed.append(PlacedKey(key: Key(id: "space", label: "space", spokenName: "space", action: .space,
                                         category: .space, width: 5),
                                position: KeyPosition(row: 3, column: 1), frame: space))
        placed.append(PlacedKey(key: Key(id: "return", label: "Done", spokenName: "done searching", action: .returnKey,
                                         category: .action, width: 1.5),
                                position: KeyPosition(row: 3, column: 2), frame: frames.returnKey))
        layout.keys = placed
        return layout
    }

    /// The area the keys take, below the top area.
    func keyArea(page: CGSize) -> CGRect {
        CGRect(x: 0, y: top.maxY, width: page.width, height: max(page.height - top.maxY, 0))
    }

    /// The keys in the coordinates of the key area, which starts under the top area.
    func geometry(page: CGSize) -> KeyboardGeometry {
        let area = keyArea(page: page)
        let local = keys.map { PlacedKey(key: $0.key, position: $0.position, frame: $0.frame.offsetBy(dx: 0, dy: -area.minY)) }
        return KeyboardGeometry(size: area.size, keys: local)
    }
}
