import CoreGraphics
import Foundation

/// Frames for the More page. Everything is worked out from the letters page's key frames, so delete,
/// ABC and the globe stay where they are and the rest of the page fills the room around them.
///
/// - The direction pad is two rows of three equal keys:
///   left, up, right, then previous word, down, next word.
/// - A row of three smaller buttons sits under it (start of paragraph, end of paragraph, themes).
/// - Speak word and Speak sentence stack in the empty column above delete.
/// - Saved text, Paste and Read all sit in the bottom row, to the right of ABC (and the globe).
///
/// When the room is too short for three rows of keys that are comfortable to hit, the third row moves
/// below the pad and the left part scrolls, so the arrows stay whole.
struct ToolsPageLayout: Equatable {
    /// left, up, right, previous word, down, next word.
    var pad: [CGRect] = []
    /// start of paragraph, end of paragraph, themes.
    var utility: [CGRect] = []
    /// speak word, speak sentence.
    var speak: [CGRect] = []
    /// saved text, paste, read all.
    var bottom: [CGRect] = []
    /// The room left of delete and above the bottom row. The pad and utility row live in it.
    var visible: CGRect = .zero
    /// The height of everything in `visible`, more than its height when it scrolls.
    var contentHeight: CGFloat = 0
    /// The back button of the themes page, in the first bottom slot.
    var back: CGRect = .zero

    static let gap: CGFloat = 6
    /// The tallest a key gets, so iPad keys are not huge.
    static let maxKeyHeight: CGFloat = 72
    /// Keys under this height are too small to hit comfortably, so the layout scrolls instead.
    static let comfortableKeyHeight: CGFloat = 40

    static func make(page: CGSize, frames: PageKeyFrames?, showsNextKeyboard: Bool) -> ToolsPageLayout {
        var layout = ToolsPageLayout()
        guard page.width > 0, page.height > 0 else { return layout }
        let gap = Self.gap
        let rowTop = min(frames?.bottomRow.minY ?? page.height * 0.75, page.height)
        let width = PageDeleteKey.widthBesideDelete(frames?.delete, pageWidth: page.width)
        layout.visible = CGRect(x: 0, y: 0, width: width, height: max(rowTop, 0))

        // The left part.
        let columnWidth = max((width - gap * 4) / 3, 1)
        func columns(y: CGFloat, height: CGFloat) -> [CGRect] {
            (0..<3).map { CGRect(x: gap + CGFloat($0) * (columnWidth + gap), y: y, width: columnWidth, height: height) }
        }
        let fitting = (layout.visible.height - gap * 4) / 3
        if fitting >= comfortableKeyHeight {
            let height = min(fitting, maxKeyHeight)
            // Spare room (an iPad) is split above and below, so the keys sit in the middle.
            let top = gap + max(layout.visible.height - gap * 4 - height * 3, 0) / 2
            let first = columns(y: top, height: height)
            let second = columns(y: top + height + gap, height: height)
            let third = columns(y: top + (height + gap) * 2, height: height)
            layout.pad = first + second
            layout.utility = third
            layout.contentHeight = layout.visible.height
        } else {
            let padHeight = max(min((layout.visible.height - gap * 3) / 2, maxKeyHeight), 1)
            let first = columns(y: gap, height: padHeight)
            let second = columns(y: gap * 2 + padHeight, height: padHeight)
            layout.pad = first + second
            let utilityHeight = comfortableKeyHeight + 4
            layout.utility = columns(y: gap * 3 + padHeight * 2, height: utilityHeight)
            layout.contentHeight = gap * 4 + padHeight * 2 + utilityHeight
        }

        // The column above delete.
        if let delete = frames?.delete {
            let columnHeight = max(delete.minY - gap * 2, 0)
            let height = max(min((columnHeight - gap) / 2, 96), 0)
            let x = delete.minX
            layout.speak = [
                CGRect(x: x, y: gap, width: delete.width, height: height),
                CGRect(x: x, y: gap * 2 + height, width: delete.width, height: height),
            ]
        }

        // The bottom row, right of ABC and the globe.
        if let frames {
            let start = (showsNextKeyboard ? (frames.nextKeyboard ?? frames.back) : frames.back).maxX + gap
            let slot = max((page.width - gap - start - gap * 2) / 3, 1)
            layout.bottom = (0..<3).map {
                CGRect(x: start + CGFloat($0) * (slot + gap), y: frames.back.minY, width: slot, height: frames.back.height)
            }
            layout.back = layout.bottom[0]
        }
        return layout
    }

    /// The point size of an arrow symbol. It follows the theme's label size a little, but always
    /// leaves a margin so the symbol stays inside its key.
    static func symbolSize(in frame: CGRect, labelScale: Double) -> CGFloat {
        let side = min(frame.width, frame.height)
        let scale = min(max(labelScale, 0.6), 1.25)
        return max(side * 0.55 * scale, 12)
    }

    /// How many columns of theme buttons fit in a row, at least one.
    static func themeColumns(width: CGFloat) -> Int {
        max(Int((width - gap) / (150 + gap)), 1)
    }
}
