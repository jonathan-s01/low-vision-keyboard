import CoreGraphics
import KeyboardCore

enum PopupRules {
    /// Width and height as multiples of the key's, and the smallest each may be in points.
    private static func proportions(_ size: KeyPopupSize) -> (width: CGFloat, height: CGFloat, minWidth: CGFloat, minHeight: CGFloat) {
        switch size {
        case .small: (1.25, 1.3, 48, 52)
        case .medium: (1.5, 1.6, 56, 64)
        case .large: (2.0, 2.2, 76, 88)
        case .huge: (3.0, 0, 120, 0)
        }
    }

    /// The smallest bubble worth drawing above a key, in points. Anything shorter goes beside the key.
    static let smallestAboveHeight: CGFloat = 36

    /// Where the key bubble goes, in the same space as `key` and `bounds`.
    ///
    /// `bounds` is the whole keyboard, including the preview strip, so a bubble over a top row key
    /// may draw over the strip. iOS only stops drawing above the keyboard's own top edge.
    ///
    /// Normally it sits above the key at the chosen size. When that doesn't fit, it tries each smaller
    /// size in turn and uses the largest that fits above the key. If even the smallest doesn't, it
    /// fills the room above the key when there are at least `smallestAboveHeight` points. Only
    /// when there is less than that does it go beside the key. The huge size is different: it is
    /// about three keys wide and most of the keyboard high, so it goes to the side of the finger
    /// where there is more room and never covers the pressed key. The result is always inside `bounds`.
    /// - Parameter scale: a per-key multiplier on the chosen size.
    static func frame(for key: CGRect, in bounds: CGRect, size: KeyPopupSize = .medium,
                      scale: CGFloat = 1, gap: CGFloat = 6) -> CGRect {
        let factor = min(max(scale, 0.5), 2)
        if size == .huge { return hugeFrame(for: key, in: bounds, factor: factor, gap: gap) }
        let sizes: [KeyPopupSize] = [.large, .medium, .small]
        let tryOrder = sizes.drop { $0 != size }
        for candidate in tryOrder {
            let frame = natural(candidate, for: key, in: bounds, factor: factor, gap: gap)
            if frame.minY >= bounds.minY { return clamped(frame, in: bounds) }
        }
        let room = key.minY - gap - bounds.minY
        let smallest = natural(.small, for: key, in: bounds, factor: factor, gap: gap)
        if room >= smallestAboveHeight {
            // Still a real bubble above the key, only shorter than any standard size.
            let frame = CGRect(x: smallest.minX, y: bounds.minY, width: smallest.width, height: room)
            return clamped(frame, in: bounds)
        }
        // Beside the key, level with it, on the side with more room, at the chosen size.
        let chosen = natural(size, for: key, in: bounds, factor: factor, gap: gap)
        let placeRight = key.midX < bounds.midX
        let x = placeRight ? key.maxX + gap : key.minX - gap - chosen.width
        return clamped(CGRect(x: x, y: key.midY - chosen.height / 2, width: chosen.width, height: chosen.height),
                       in: bounds)
    }

    /// The bubble of one size, straight above the key, even if that runs off the top.
    private static func natural(_ size: KeyPopupSize, for key: CGRect, in bounds: CGRect, factor: CGFloat,
                                gap: CGFloat) -> CGRect {
        let shape = proportions(size)
        let width = min(max(key.width * shape.width, shape.minWidth) * factor, bounds.width)
        let height = min(max(key.height * shape.height, shape.minHeight) * factor, bounds.height)
        return CGRect(x: key.midX - width / 2, y: key.minY - gap - height, width: width, height: height)
    }

    private static func hugeFrame(for key: CGRect, in bounds: CGRect, factor: CGFloat, gap: CGFloat) -> CGRect {
        let proportion = proportions(.huge)
        var width = max(key.width * proportion.width, proportion.minWidth) * factor
        let height = min(bounds.height * 0.85 * min(factor, 1.1), bounds.height)
        // The finger covers about a key either side of the pressed key's centre.
        let finger = key.insetBy(dx: -key.width * 0.5, dy: 0)
        let leftRoom = finger.minX - bounds.minX - gap
        let rightRoom = bounds.maxX - finger.maxX - gap
        let placeRight = rightRoom >= leftRoom
        width = min(width, max(placeRight ? rightRoom : leftRoom, key.width), bounds.width)
        let x = placeRight ? finger.maxX + gap : finger.minX - gap - width
        let y = bounds.midY - height / 2
        return clamped(CGRect(x: x, y: y, width: width, height: height), in: bounds)
    }

    private static func clamped(_ frame: CGRect, in bounds: CGRect) -> CGRect {
        var result = frame
        result.origin.x = min(max(result.minX, bounds.minX), bounds.maxX - result.width)
        result.origin.y = min(max(result.minY, bounds.minY), bounds.maxY - result.height)
        return result
    }
}
