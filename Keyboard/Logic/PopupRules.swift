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

    /// Where the key bubble goes, in the same space as `key` and `bounds`.
    ///
    /// Normally it sits above the key. When there is no room above, it shrinks to the room there
    /// is, and if even that is too small it goes beside the key. The huge size is different: it is
    /// about three keys wide and most of the keyboard high, so it goes to the side of the finger
    /// where there is more room and never covers the pressed key. The result is always inside `bounds`.
    /// - Parameter scale: a per-key multiplier on the chosen size.
    static func frame(for key: CGRect, in bounds: CGRect, size: KeyPopupSize = .medium,
                      scale: CGFloat = 1, gap: CGFloat = 6) -> CGRect {
        let factor = min(max(scale, 0.5), 2)
        let shape = proportions(size)
        if size == .huge { return hugeFrame(for: key, in: bounds, factor: factor, gap: gap) }
        let width = min(max(key.width * shape.width, shape.minWidth) * factor, bounds.width)
        var height = min(max(key.height * shape.height, shape.minHeight) * factor, bounds.height)
        var frame = CGRect(x: key.midX - width / 2, y: key.minY - gap - height, width: width, height: height)
        if frame.minY < bounds.minY {
            let room = key.minY - gap - bounds.minY
            if room >= max(key.height, 44) {
                // Still a real bubble above the key, only shorter.
                height = room
                frame = CGRect(x: frame.minX, y: bounds.minY, width: width, height: height)
            } else {
                // Beside the key, level with it, on the side with more room.
                let placeRight = key.midX < bounds.midX
                let x = placeRight ? key.maxX + gap : key.minX - gap - width
                frame = CGRect(x: x, y: key.midY - height / 2, width: width, height: height)
            }
        }
        return clamped(frame, in: bounds)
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
