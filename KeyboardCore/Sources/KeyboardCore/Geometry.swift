import CoreGraphics
import Foundation

/// A key with the place it is drawn and the position that themes use.
public struct PlacedKey: Hashable, Sendable {
    public let key: Key
    public let position: KeyPosition
    public let frame: CGRect
}

/// Turns a layout into key frames. The keyboard and the app's preview share it, so they match.
public struct KeyboardGeometry: Hashable, Sendable {
    /// The optional number row sits above row 0 and doesn't renumber the other rows.
    public static let numberRowIndex = -1

    public let size: CGSize
    public let keys: [PlacedKey]
    /// The middle of the gap under the number row, or nil when there is no number row or no gap.
    public let dividerY: Double?

    /// - Parameter hidden: ids to leave out. Their width goes to the space bar, and the
    ///   other keys keep their theme positions.
    /// - Parameter numberRowGap: extra points between the number row and the rows under it.
    public init(layout: KeyboardLayout, size: CGSize, spacing: Double,
                showsNumberRow: Bool = false, hidden: Set<String> = [], numberRowGap: Double = 0) {
        self.size = size
        var rows = layout.rows.enumerated().map { (index: $0.offset, keys: $0.element) }
        if showsNumberRow, layout.page == .letters {
            rows.insert((Self.numberRowIndex, KeyboardLayout.numbers.rows[0]), at: 0)
        }
        let fullWidth = layout.rows.map { $0.reduce(0) { $0 + $1.width } }.max() ?? 1
        let hasNumberRow = rows.first?.index == Self.numberRowIndex
        // Keep the gap small enough that the rows never get squashed to nothing.
        let gap = hasNumberRow && rows.count > 1 ? min(max(numberRowGap, 0), size.height * 0.25) : 0
        let rowHeight = (size.height - gap) / Double(max(rows.count, 1))
        dividerY = gap > 0 ? rowHeight + gap / 2 : nil
        var placed: [PlacedKey] = []
        for (line, row) in rows.enumerated() {
            let freed = row.keys.filter { hidden.contains($0.id) }.reduce(0) { $0 + $1.width }
            let visible = row.keys.enumerated().filter { !hidden.contains($0.element.id) }
            let widths = visible.map { $0.element.width + ($0.element.action == .space ? freed : 0) }
            let total = widths.reduce(0, +)
            guard total > 0 else { continue }
            // A slightly short row is centred, like row 2 of QWERTY. A much shorter one is stretched.
            // The small allowance keeps the choice from depending on rounding in the key widths:
            // nine keys in a ten key row used to be stretched or centred by accident.
            let unit = size.width / (total < fullWidth - 1 - 1e-9 ? total : max(fullWidth, total))
            var x = (size.width - total * unit) / 2
            for (item, width) in zip(visible, widths) {
                let top = Double(line) * rowHeight + (hasNumberRow && line > 0 ? gap : 0)
                let cell = CGRect(x: x, y: top, width: width * unit, height: rowHeight)
                placed.append(PlacedKey(key: item.element,
                                        position: KeyPosition(row: row.index, column: item.offset),
                                        frame: cell.insetBy(dx: spacing / 2, dy: spacing / 2)))
                x += width * unit
            }
        }
        keys = placed
    }

    /// The closest key, so the gaps between keys still work. Nil only outside the keyboard.
    public func key(at point: CGPoint) -> PlacedKey? {
        guard CGRect(origin: .zero, size: size).contains(point) else { return nil }
        return keys.min { Self.distance(from: point, to: $0.frame) < Self.distance(from: point, to: $1.frame) }
    }

    /// Centres of the single-letter keys, for swipe typing.
    public var letterCenters: [Character: CGPoint] {
        var centers: [Character: CGPoint] = [:]
        for placed in keys {
            guard case .character(let text) = placed.key.action, text.count == 1,
                  let letter = text.first, letter.isLetter else { continue }
            centers[letter] = CGPoint(x: placed.frame.midX, y: placed.frame.midY)
        }
        return centers
    }

    private static func distance(from point: CGPoint, to frame: CGRect) -> Double {
        let dx = max(frame.minX - point.x, 0, point.x - frame.maxX)
        let dy = max(frame.minY - point.y, 0, point.y - frame.maxY)
        return dx * dx + dy * dy
    }
}
