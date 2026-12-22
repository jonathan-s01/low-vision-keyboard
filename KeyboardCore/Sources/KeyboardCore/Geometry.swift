import CoreGraphics
import Foundation

/// A key with the place it is drawn and the position that themes use.
public struct PlacedKey: Hashable, Sendable {
    public let key: Key
    public let position: KeyPosition
    public let frame: CGRect

    public init(key: Key, position: KeyPosition, frame: CGRect) {
        self.key = key
        self.position = position
        self.frame = frame
    }
}

/// Turns a layout into key frames. The keyboard and the app's preview share it, so they match.
public struct KeyboardGeometry: Hashable, Sendable {
    /// The optional number row sits above row 0 and doesn't renumber the other rows.
    public static let numberRowIndex = -1

    public let size: CGSize
    public let keys: [PlacedKey]
    /// The middle of the gap under the number row, or nil when there is no number row or no gap.
    public let dividerY: Double?

    /// A geometry with frames chosen by the caller, such as the search keyboard that borrows
    /// the letters page's frames.
    public init(size: CGSize, keys: [PlacedKey], dividerY: Double? = nil) {
        self.size = size
        self.keys = keys
        self.dividerY = dividerY
    }

    /// - Parameter hidden: ids to leave out. Their width goes to the space bar, and the
    ///   other keys keep their theme positions.
    /// - Parameter numberRowGap: extra points between the number row and the rows under it.
    /// - Parameter letters: for the numbers and symbols pages. The page's last two rows then sit
    ///   exactly where the letters page has its last two rows, and the key at each end of the
    ///   second to last row (the page switch and delete) and every key of the bottom row take the
    ///   letters page's frames. So 123, ABC and delete never move or change size when the page
    ///   changes. The rows above share the room that is left.
    public init(layout: KeyboardLayout, size: CGSize, spacing: Double,
                showsNumberRow: Bool = false, hidden: Set<String> = [], numberRowGap: Double = 0,
                matching letters: KeyboardLayout? = nil) {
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

        // The letters page's last two rows, when this page has to line up with them.
        var anchorRows: [[CGRect]] = []
        if let letters, layout.page != .letters, layout.rows.count >= 3, size.width > 0, size.height > 0 {
            let reference = KeyboardGeometry(layout: letters, size: size, spacing: spacing,
                                             showsNumberRow: showsNumberRow, hidden: hidden,
                                             numberRowGap: numberRowGap)
            if let last = reference.keys.map(\.position.row).max(), last >= 1 {
                func cells(_ row: Int) -> [CGRect] {
                    reference.keys.filter { $0.position.row == row }
                        .map { $0.frame.insetBy(dx: -spacing / 2, dy: -spacing / 2) }
                }
                let pair = [cells(last - 1), cells(last)]
                let visibleLast = layout.rows[layout.rows.count - 1].filter { !hidden.contains($0.id) }.count
                if pair[0].count >= 2, pair[1].count == visibleLast { anchorRows = pair }
            }
        }
        let aligned = !anchorRows.isEmpty
        let upperCount = max(rows.count - 2, 1)
        let upperHeight = aligned ? (anchorRows[0].map { Double($0.minY) }.min() ?? 0) / Double(upperCount) : rowHeight

        var placed: [PlacedKey] = []
        for (line, row) in rows.enumerated() {
            let freed = row.keys.filter { hidden.contains($0.id) }.reduce(0) { $0 + $1.width }
            let visible = row.keys.enumerated().filter { !hidden.contains($0.element.id) }
            let widths = visible.map { $0.element.width + ($0.element.action == .space ? freed : 0) }
            let total = widths.reduce(0, +)
            guard total > 0 else { continue }
            var top = Double(line) * rowHeight + (hasNumberRow && line > 0 ? gap : 0)
            var height = rowHeight
            var cells: [CGRect] = []
            let fromEnd = rows.count - 1 - line
            if aligned, fromEnd < 2 {
                let anchors = anchorRows[1 - fromEnd]
                let anchorTop = anchors.map { Double($0.minY) }.min() ?? top
                top = anchorTop
                height = (anchors.map { Double($0.maxY) }.max() ?? anchorTop) - anchorTop
                if fromEnd == 0 {
                    cells = anchors
                } else if visible.count >= 2 {
                    // The two ends match the letters page. The keys between share what is left.
                    let first = anchors[0], end = anchors[anchors.count - 1]
                    let middle = widths[1..<(widths.count - 1)]
                    let middleTotal = middle.reduce(0, +)
                    var x = first.maxX
                    let room = end.minX - first.maxX
                    cells = [first]
                    for width in middle {
                        let share = middleTotal > 0 ? room * width / middleTotal : 0
                        cells.append(CGRect(x: x, y: top, width: share, height: height))
                        x += share
                    }
                    cells.append(end)
                }
            } else if aligned {
                top = Double(line) * upperHeight
                height = upperHeight
            }
            if cells.count != visible.count {
                // A slightly short row is centred, like row 2 of QWERTY. A much shorter one is stretched.
                // The small allowance keeps the choice from depending on rounding in the key widths:
                // nine keys in a ten key row used to be stretched or centred by accident.
                let unit = size.width / (total < fullWidth - 1 - 1e-9 ? total : max(fullWidth, total))
                var x = (size.width - total * unit) / 2
                cells = widths.map { width in
                    defer { x += width * unit }
                    return CGRect(x: x, y: top, width: width * unit, height: height)
                }
            }
            for (item, cell) in zip(visible, cells) {
                placed.append(PlacedKey(key: item.element,
                                        position: KeyPosition(row: row.index, column: item.offset),
                                        frame: cell.insetBy(dx: spacing / 2, dy: spacing / 2)))
            }
        }
        keys = placed
    }

    /// The numbers and symbols pages line up with the letters page.
    public static func page(_ layout: KeyboardLayout, letters: KeyboardLayout, size: CGSize, spacing: Double,
                            showsNumberRow: Bool = false, hidden: Set<String> = [],
                            numberRowGap: Double = 0) -> KeyboardGeometry {
        KeyboardGeometry(layout: layout, size: size, spacing: spacing, showsNumberRow: showsNumberRow,
                         hidden: hidden, numberRowGap: numberRowGap, matching: letters)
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

extension KeyboardGeometry {
    /// A key width and a row height, the units a tap correction is measured in. The width is a plain
    /// letter-sized key (weight 1) and the height is the bottom row's, which sits in the same place on
    /// every page, so the same correction means the same distance on letters, numbers and symbols.
    public var tapUnits: CGSize {
        let unit = keys.first { $0.key.width == 1 } ?? keys.first
        let bottom = keys.first { $0.key.action == .space } ?? unit
        return CGSize(width: unit?.frame.width ?? 0, height: bottom?.frame.height ?? 0)
    }

    /// Where a touch counts as landing once `correction` is taken off it. Always inside the keyboard, so
    /// keys at the edges stay reachable: a correction can push a touch against the edge, never off it.
    public func correctedPoint(_ point: CGPoint, by correction: TapCorrection) -> CGPoint {
        guard !correction.isZero, size.width > 0, size.height > 0 else { return point }
        let units = tapUnits
        guard units.width > 0, units.height > 0 else { return point }
        let shift = correction.offset(atX: point.x / size.width, y: point.y / size.height)
        func inside(_ value: Double, _ length: Double) -> Double { min(max(value, 0), length.nextDown) }
        return CGPoint(x: inside(point.x - shift.x * units.width, size.width),
                       y: inside(point.y - shift.y * units.height, size.height))
    }

    /// The key a tap at `point` hits for a person whose taps land off by `correction`. Nil only when the
    /// touch itself is outside the keyboard.
    public func key(at point: CGPoint, correctedBy correction: TapCorrection) -> PlacedKey? {
        guard CGRect(origin: .zero, size: size).contains(point) else { return nil }
        return key(at: correctedPoint(point, by: correction))
    }
}
