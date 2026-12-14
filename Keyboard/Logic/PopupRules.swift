import CoreGraphics

enum PopupRules {
    /// Where the key popup goes. It sits above the key, or beside it when there is no room above,
    /// and always stays inside the keyboard.
    static func frame(for key: CGRect, in bounds: CGRect, gap: CGFloat = 6) -> CGRect {
        let width = max(key.width * 1.5, 56)
        let height = max(key.height * 1.6, 64)
        var frame = CGRect(x: key.midX - width / 2, y: key.minY - gap - height, width: width, height: height)
        if frame.minY < bounds.minY {
            // Top row: beside the key, on the side with more room, level with it.
            let placeRight = key.midX < bounds.midX
            let x = placeRight ? key.maxX + gap : key.minX - gap - width
            frame = CGRect(x: x, y: key.midY - height / 2, width: width, height: height)
        }
        frame.origin.x = min(max(frame.minX, bounds.minX), bounds.maxX - width)
        frame.origin.y = min(max(frame.minY, bounds.minY), bounds.maxY - height)
        return frame
    }
}
