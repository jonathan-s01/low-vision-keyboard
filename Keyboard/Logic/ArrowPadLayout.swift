import CoreGraphics
import Foundation

/// The direction pad on the More page: left and right are tall, up and down are stacked between
/// them. It is sized to sit fully inside the room the page has, so no arrow is ever cut off, and it
/// stays a modest size so the other buttons stay in reach.
struct ArrowPadLayout: Equatable {
    var left: CGRect
    var right: CGRect
    var up: CGRect
    var down: CGRect

    /// The tallest an up or down key gets.
    static let maxCellHeight: CGFloat = 56
    /// The widest a left or right key gets, relative to the height of an up key.
    static let maxWidthRatio: CGFloat = 1.8

    var bounds: CGRect { left.union(right).union(up).union(down) }
    var frames: [CGRect] { [left, right, up, down] }

    /// `available` is the page's visible room (not the scrolling content). The pad is centred
    /// horizontally and starts `gap` from the top.
    static func make(in available: CGSize, gap: CGFloat = 8) -> ArrowPadLayout? {
        guard available.width > gap * 4, available.height > gap * 3 else { return nil }
        let fitHeight = (available.height - gap * 3) / 2
        let height = max(min(fitHeight, maxCellHeight), 1)
        let fitWidth = (available.width - gap * 4) / 3
        let width = max(min(fitWidth, height * maxWidthRatio), 1)
        let padWidth = width * 3 + gap * 2
        let x = (available.width - padWidth) / 2
        let tall = height * 2 + gap
        return ArrowPadLayout(
            left: CGRect(x: x, y: gap, width: width, height: tall),
            right: CGRect(x: x + (width + gap) * 2, y: gap, width: width, height: tall),
            up: CGRect(x: x + width + gap, y: gap, width: width, height: height),
            down: CGRect(x: x + width + gap, y: gap + height + gap, width: width, height: height))
    }

    /// The point size of an arrow symbol. It follows the theme's label size a little, but always
    /// leaves a margin so the symbol stays inside its key.
    static func symbolSize(in frame: CGRect, labelScale: Double) -> CGFloat {
        let side = min(frame.width, frame.height)
        let scale = min(max(labelScale, 0.6), 1.25)
        return max(side * 0.55 * scale, 12)
    }
}
