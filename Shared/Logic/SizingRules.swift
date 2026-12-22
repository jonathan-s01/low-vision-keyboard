import CoreGraphics
import Foundation
import KeyboardCore

enum KeyboardSizing {
    /// The whole keyboard, strip included.
    /// `rows` is how many key rows the letters page has, so six rows still get room.
    static func height(screen: CGSize, fraction: Double, isPad: Bool, rows: Int = 4,
                       stripShown: Bool = true) -> CGFloat {
        let isLandscape = screen.width > screen.height
        let share = min(max(fraction, 0.25), 0.5)
        let wanted = screen.height * share
        let base: CGFloat = isPad ? (isLandscape ? 220 : 260) : (isLandscape ? 160 : 216)
        let minimum = rows > 4 ? max(base, CGFloat(rows) * 30 + (stripShown ? 44 : 0)) : base
        let maximum: CGFloat = min(max(screen.height * 0.5, minimum), isPad ? 520 : 440)
        return min(max(wanted, minimum), maximum)
    }

    /// The emoji keyboard's own height, from its own setting. It has no preview strip, and may be a little
    /// taller than the letters keyboard can be.
    static func emojiHeight(screen: CGSize, fraction: Double, isPad: Bool) -> CGFloat {
        let isLandscape = screen.width > screen.height
        let share = min(max(fraction, 0.25), 0.6)
        let minimum: CGFloat = isPad ? (isLandscape ? 220 : 260) : (isLandscape ? 160 : 216)
        let maximum: CGFloat = min(max(screen.height * 0.6, minimum), isPad ? 600 : 480)
        return min(max(screen.height * share, minimum), maximum)
    }

    static func stripHeight(total: CGFloat, shown: Bool) -> CGFloat {
        shown ? min(max(total * 0.16, 44), 64) : 0
    }

    /// The bar with back, delete and next keyboard on the emoji and saved text pages.
    static func barHeight(content: CGFloat) -> CGFloat {
        min(max(content / 4, 44), 72)
    }
}

/// Where the letters page draws the keys the other pages must not move: delete, the page switch key
/// at the bottom left (123 on letters, ABC elsewhere), the globe, and the whole bottom row. They
/// come from the same geometry as the letters page, so the finger finds them in the same place.
///
/// The frames are anchored to the bottom of the keyboard. A page taller than the letters page (it
/// also covers the preview strip, or grows while searching) gets the extra room above, and the keys
/// stay the same distance from the bottom edge.
struct PageKeyFrames: Equatable {
    var delete: CGRect
    var back: CGRect
    /// Where the globe sits when iOS asks for one. Taken with the globe shown, so the other keys
    /// don't move when it appears.
    var nextKeyboard: CGRect?
    /// The More key and the return key of the letters page's bottom row.
    var tools: CGRect
    var returnKey: CGRect
    /// From the top of the bottom row's keys to the bottom of the keyboard.
    var bottomRow: CGRect
    /// Every key of the letters page by id, for pages that borrow its frames, such as emoji search.
    var all: [String: CGRect] = [:]
    /// The space between neighbouring keys.
    var spacing: CGFloat = 4

    /// The key nearest the top of the letters page. The emoji search keyboard measures its top area
    /// from it, and a custom layout may not have a Q.
    var topKey: CGRect? { all.values.min { $0.minY < $1.minY } }

    /// `size` is the room the letters page itself has. `pageHeight` is the height of the page the keys
    /// go on, which is at least that. Taller pages get their keys at the same distance from the bottom.
    static func make(letters: KeyboardLayout, size: CGSize, spacing: Double, showsNumberRow: Bool,
                     numberRowGap: Double, pageHeight: CGFloat? = nil) -> PageKeyFrames? {
        guard size.width > 0, size.height > 0 else { return nil }
        let geometry = KeyboardGeometry(layout: letters, size: size, spacing: spacing,
                                        showsNumberRow: showsNumberRow, numberRowGap: numberRowGap)
        let dy = max((pageHeight ?? size.height) - size.height, 0)
        let height = size.height + dy
        func shifted(_ rect: CGRect) -> CGRect { rect.offsetBy(dx: 0, dy: dy) }
        func frame(_ id: String) -> CGRect? { geometry.keys.first { $0.key.id == id }.map { shifted($0.frame) } }
        // A custom page may have these keys under other ids, so fall back to the action.
        func frame(_ id: String, action: KeyAction) -> CGRect? {
            frame(id) ?? geometry.keys.first { $0.key.action == action }.map { shifted($0.frame) }
        }
        guard let delete = frame("backspace", action: .backspace), let back = frame("page.numbers", action: .page(.numbers)),
              let tools = frame("page.tools", action: .page(.tools)), let returnKey = frame("return", action: .returnKey)
        else { return nil }
        let last = geometry.keys.map(\.position.row).max() ?? 0
        let bottom = geometry.keys.filter { $0.position.row == last }.map { shifted($0.frame) }
        guard let first = bottom.first else { return nil }
        let row = bottom.reduce(first) { $0.union($1) }
        var all: [String: CGRect] = [:]
        for placed in geometry.keys { all[placed.key.id] = shifted(placed.frame) }
        // Pages that borrow these frames look them up by the standard ids.
        if all["backspace"] == nil { all["backspace"] = delete }
        if all["space"] == nil, let space = frame("space", action: .space) { all["space"] = space }
        return PageKeyFrames(delete: delete, back: back, nextKeyboard: frame("nextKeyboard", action: .nextKeyboard), tools: tools,
                             returnKey: returnKey,
                             bottomRow: CGRect(x: 0, y: row.minY, width: size.width, height: height - row.minY),
                             all: all, spacing: CGFloat(spacing))
    }
}

enum PageDeleteKey {
    /// Where the letters page draws its delete key, in the coordinates of a page the same size as the
    /// key grid. The More, emoji and saved text pages put their delete key exactly here, so the
    /// finger finds it in the same place. It comes from the same geometry the letters page uses.
    static func frame(layout: KeyboardLayout, size: CGSize, spacing: Double, showsNumberRow: Bool,
                      numberRowGap: Double) -> CGRect? {
        guard size.width > 0, size.height > 0 else { return nil }
        let geometry = KeyboardGeometry(layout: layout, size: size, spacing: spacing,
                                        showsNumberRow: showsNumberRow, numberRowGap: numberRowGap)
        return geometry.keys.first { $0.key.action == .backspace }?.frame
    }

    /// The width a page has left beside the delete key, so nothing sits under it.
    static func widthBesideDelete(_ delete: CGRect?, pageWidth: CGFloat, gap: CGFloat = 4) -> CGFloat {
        guard let delete else { return pageWidth }
        return max(min(delete.minX - gap, pageWidth), 0)
    }
}

enum SpeechParameters {
    static let lowPitch: Float = 0.7

    static func rate(_ settings: SpeechSettings) -> Float { Float(min(max(settings.rate, 0), 1)) }
    static func volume(_ settings: SpeechSettings) -> Float { Float(min(max(settings.volume, 0), 1)) }
    static func pitch(_ utterance: Utterance) -> Float { utterance.pitch == .low ? lowPitch : 1 }

    /// Our speech stays quiet while VoiceOver talks, unless the person asked for both.
    /// With direct touch, VoiceOver no longer reads the keys, so our speech must.
    static func isAllowed(_ settings: SpeechSettings, voiceOverRunning: Bool, directTouch: Bool = false) -> Bool {
        !voiceOverRunning || settings.speaksWhileVoiceOverRuns || directTouch
    }
}

struct TouchPolicy: Equatable {
    var allowsSwipe: Bool
    var typesOnTouch: Bool
    var restDelay: Double
    var deleteRepeatDelay: Double
    var deleteRepeatInterval: Double
    var deleteFastDelay: Double
    var speakLastWordDelay: Double
    var savedTextHoldDelay: Double
    var ignoresMultipleFingers: Bool
    /// Where this person's taps land. Taken off a touch before the key under it is found.
    var tapCorrection: TapCorrection

    init(_ typing: TypingSettings) {
        allowsSwipe = typing.allowsSwipe
        typesOnTouch = typing.typesOnTouch
        restDelay = max(typing.restDelay, 0.1)
        deleteRepeatDelay = max(typing.deleteRepeatDelay, 0.1)
        deleteRepeatInterval = max(typing.deleteRepeatInterval, 0.03)
        deleteFastDelay = max(typing.deleteFastDelay, 0.2)
        speakLastWordDelay = max(typing.speakLastWordDelay, 0.1)
        savedTextHoldDelay = max(typing.savedTextHoldDelay, 0.2)
        ignoresMultipleFingers = typing.ignoresMultipleFingers
        tapCorrection = typing.tapCorrection.clamped
    }

    /// Holds start after the rest delay, so resting always means exploring first.
    var accentDelay: Double { restDelay + 0.5 }
    var cursorDelay: Double { restDelay + 0.4 }
    var deleteHoldDelay: Double { max(deleteRepeatDelay, restDelay + 0.1) }
    /// When repeating starts, counted from the first touch.
    var deleteRepeatStart: Double { typesOnTouch ? deleteRepeatDelay : deleteHoldDelay }
    /// How long after repeating starts delete switches to whole words.
    var deleteWordsAfterRepeatStart: Double {
        DeleteRules.fastThreshold(requested: deleteFastDelay, repeatStart: deleteRepeatStart) - deleteRepeatStart
    }
    var deleteWordInterval: Double { DeleteRules.wordInterval(characterInterval: deleteRepeatInterval) }
}

enum TouchRules {
    /// The standard hold on More before it speaks the last word instead of opening the page.
    static let speakLastWordDelay = 0.25

    /// More than about half a key.
    static func movedFar(from start: CGPoint, to point: CGPoint, keyWidth: CGFloat) -> Bool {
        hypot(point.x - start.x, point.y - start.y) > keyWidth * 0.5
    }

    static func cursorStepWidth(keyWidth: CGFloat) -> CGFloat { max(keyWidth * 0.35, 8) }

    static func isLetter(_ key: Key) -> Bool {
        if case .character(let text) = key.action, text.count == 1, text.first?.isLetter == true {
            return true
        }
        return false
    }

    /// A swipe over one key is a tap with a slip.
    static func isTapLike(visitedLetterKeys: Int) -> Bool { visitedLetterKeys <= 1 }
}

extension KeyboardGeometry {
    var letterKeyWidth: CGFloat {
        keys.first { TouchRules.isLetter($0.key) }?.frame.width ?? 40
    }
}

extension ResolvedKeyStyle {
    /// The look of a key under a finger: text and fill swap.
    func pressed(over keyboardBackground: RGBAColor) -> ResolvedKeyStyle {
        var result = self
        let fill = background.composited(over: keyboardBackground)
        result.background = text.composited(over: fill)
        result.text = fill
        return result
    }
}

extension Theme {
    /// Bold Text makes every label at least bold.
    func boldened() -> Theme {
        func bump(_ weight: KeyFontWeight) -> KeyFontWeight {
            switch weight {
            case .regular, .medium, .semibold: .bold
            default: weight
            }
        }
        var copy = self
        copy.base.fontWeight = bump(base.fontWeight)
        copy.rules = rules.map {
            var rule = $0
            if let weight = rule.style.fontWeight { rule.style.fontWeight = bump(weight) }
            return rule
        }
        return copy
    }

    /// The style of a key from the standard layouts, for buttons that aren't on the grid.
    func style(forKeyID id: String) -> ResolvedKeyStyle {
        if let part = EmojiPart(keyID: id) { return style(forEmojiPart: part) }
        for layout in [KeyboardLayout.letters, .numbers] {
            if let position = layout.position(of: id) {
                let key = layout.rows[position.row][position.column]
                return style(for: key, at: position)
            }
        }
        return base
    }
}

enum ChoiceLayout {
    /// Frames for large choices: one row up to four, then two or more rows.
    static func frames(count: Int, in size: CGSize, spacing: CGFloat = 8) -> [CGRect] {
        guard count > 0, size.width > 0, size.height > 0 else { return [] }
        let columns = count <= 4 ? count : min(4, Int((Double(count) / 2).rounded(.up)))
        let rows = Int((Double(count) / Double(columns)).rounded(.up))
        let width = (size.width - spacing * CGFloat(columns + 1)) / CGFloat(columns)
        let height = min((size.height - spacing * CGFloat(rows + 1)) / CGFloat(rows), width * 1.4)
        let top = (size.height - (height * CGFloat(rows) + spacing * CGFloat(rows - 1))) / 2
        return (0..<count).map { index in
            let row = index / columns
            let column = index % columns
            let inRow = min(columns, count - row * columns)
            let rowWidth = width * CGFloat(inRow) + spacing * CGFloat(inRow - 1)
            let left = (size.width - rowWidth) / 2
            return CGRect(x: left + CGFloat(column) * (width + spacing),
                          y: top + CGFloat(row) * (height + spacing), width: width, height: height)
        }
    }
}
