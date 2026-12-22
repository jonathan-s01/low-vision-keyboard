import CoreGraphics
import Foundation

/// Lines drawn in the gaps between keys: between rows, between the keys of a row, or both (a grid).
/// Rows are counted on the page shown, like the theme editor's row choices: the optional number row
/// is `KeyboardGeometry.numberRowIndex` (-1) and the rows under it start at 0.
public struct KeyLines: Codable, Hashable, Sendable {
    public enum ColumnMode: String, Codable, Hashable, Sendable {
        case none, all, chosenRows
    }

    /// The simple choices. Anything else is "custom".
    public enum Preset: String, CaseIterable, Hashable, Sendable {
        case none, underNumberRow, everyRow, grid, custom
    }

    /// The line under row `r` is drawn on every page that has a row `r` and a row after it.
    /// The number row is -1.
    public var rowGaps: Set<Int>
    /// Every gap between rows, whatever the page.
    public var allRowGaps: Bool
    public var columns: ColumnMode
    /// Rows whose keys get lines between them, for `.chosenRows`. The number row is -1.
    public var columnRows: Set<Int>
    /// Nil follows the keys' text colour.
    public var color: RGBAColor?
    public var thickness: Double

    public static let thicknessRange = 1.0...8.0
    /// Fewer than this many rows is all any page has. Used to keep imported files small.
    public static let maxRowIndex = 40

    public init(rowGaps: Set<Int> = [], allRowGaps: Bool = false, columns: ColumnMode = .none,
                columnRows: Set<Int> = [], color: RGBAColor? = nil, thickness: Double = 2) {
        self.rowGaps = rowGaps
        self.allRowGaps = allRowGaps
        self.columns = columns
        self.columnRows = columnRows
        self.color = color
        self.thickness = thickness
    }

    /// What an older theme with only a number row line means.
    public init(migrating divider: NumberRowDivider) {
        self.init(rowGaps: divider.isOn ? [KeyboardGeometry.numberRowIndex] : [],
                  color: divider.color, thickness: divider.thickness)
    }

    private enum CodingKeys: String, CodingKey {
        case rowGaps, allRowGaps, columns, columnRows, color, thickness
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        rowGaps = Set(try values.decodeIfPresent([Int].self, forKey: .rowGaps) ?? [])
        allRowGaps = try values.decodeIfPresent(Bool.self, forKey: .allRowGaps) ?? false
        columns = (try? values.decodeIfPresent(ColumnMode.self, forKey: .columns)) ?? .none
        columnRows = Set(try values.decodeIfPresent([Int].self, forKey: .columnRows) ?? [])
        color = try values.decodeIfPresent(RGBAColor.self, forKey: .color)
        thickness = try values.decodeIfPresent(Double.self, forKey: .thickness) ?? 2
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(rowGaps.sorted(), forKey: .rowGaps)
        try values.encode(allRowGaps, forKey: .allRowGaps)
        try values.encode(columns, forKey: .columns)
        try values.encode(columnRows.sorted(), forKey: .columnRows)
        try values.encodeIfPresent(color, forKey: .color)
        try values.encode(thickness, forKey: .thickness)
    }

    // MARK: Questions

    public func hasLine(underRow row: Int) -> Bool { allRowGaps || rowGaps.contains(row) }

    public func hasColumnLines(inRow row: Int) -> Bool {
        switch columns {
        case .none: false
        case .all: true
        case .chosenRows: columnRows.contains(row)
        }
    }

    /// True when no line will be drawn anywhere.
    public var isEmpty: Bool {
        thickness <= 0 || (!allRowGaps && rowGaps.isEmpty && (columns == .none || (columns == .chosenRows && columnRows.isEmpty)))
    }

    /// The line under the number row is the only line: the case older themes had.
    public var isNumberRowOnly: Bool {
        !allRowGaps && rowGaps == [KeyboardGeometry.numberRowIndex]
            && (columns == .none || (columns == .chosenRows && columnRows.isEmpty))
    }

    /// Whether the line under the number row is drawn.
    public var coversNumberRowGap: Bool { thickness > 0 && hasLine(underRow: KeyboardGeometry.numberRowIndex) }

    /// The key spacing the lines need so they fit in the gaps without touching a key.
    /// Nil when nothing needs widening. The number row line alone keeps using its own gap, as it always did.
    public var requiredSpacing: Double? {
        isEmpty || isNumberRowOnly ? nil : thickness
    }

    public var preset: Preset {
        if isEmpty { return .none }
        if isNumberRowOnly { return .underNumberRow }
        if allRowGaps, columns == .none { return .everyRow }
        if allRowGaps, columns == .all { return .grid }
        return .custom
    }

    /// Changes which lines are on and keeps the colour and thickness.
    public mutating func apply(_ preset: Preset) {
        switch preset {
        case .none: rowGaps = []; allRowGaps = false; columns = .none; columnRows = []
        case .underNumberRow: rowGaps = [KeyboardGeometry.numberRowIndex]; allRowGaps = false; columns = .none; columnRows = []
        case .everyRow: rowGaps = []; allRowGaps = true; columns = .none; columnRows = []
        case .grid: rowGaps = []; allRowGaps = true; columns = .all; columnRows = []
        case .custom: break
        }
    }

    // MARK: Placement

    /// The rectangles to fill for one page. They lie in the gaps and never overlap a key frame.
    /// - Parameter numberRowGap: the theme's extra gap under the number row, which an old style
    ///   line was never thicker than.
    public func rects(in geometry: KeyboardGeometry, numberRowGap: Double) -> [CGRect] {
        guard !isEmpty, geometry.size.width > 0, geometry.size.height > 0 else { return [] }
        let usable = geometry.keys.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        let byRow = Dictionary(grouping: usable, by: { $0.position.row })
        let rowIDs = byRow.keys.sorted()
        func top(_ row: Int) -> Double { byRow[row]!.map { Double($0.frame.minY) }.min()! }
        func bottom(_ row: Int) -> Double { byRow[row]!.map { Double($0.frame.maxY) }.max()! }
        var result: [CGRect] = []

        for (index, row) in rowIDs.enumerated() where index + 1 < rowIDs.count && hasLine(underRow: row) {
            let space = top(rowIDs[index + 1]) - bottom(row)
            guard space > 0 else { continue }
            var wanted = thickness
            if isNumberRowOnly { wanted = min(wanted, max(numberRowGap, 1)) }
            let drawn = min(wanted, space)
            let middle = bottom(row) + space / 2
            result.append(CGRect(x: 0, y: middle - drawn / 2, width: geometry.size.width, height: drawn))
        }

        for (index, row) in rowIDs.enumerated() where hasColumnLines(inRow: row) {
            let keys = byRow[row]!.sorted { $0.frame.minX < $1.frame.minX }
            // Reach into the gaps above and below so the lines join up with the row lines.
            let above = index > 0 ? max(top(row) - bottom(rowIDs[index - 1]), 0) / 2 : 0
            let below = index + 1 < rowIDs.count ? max(top(rowIDs[index + 1]) - bottom(row), 0) / 2 : 0
            let y = top(row) - above
            let height = bottom(row) + below - y
            for pair in zip(keys, keys.dropFirst()) {
                let space = Double(pair.1.frame.minX - pair.0.frame.maxX)
                guard space > 0 else { continue }
                let drawn = min(thickness, space)
                let middle = Double(pair.0.frame.maxX) + space / 2
                result.append(CGRect(x: middle - drawn / 2, y: y, width: drawn, height: height))
            }
        }
        return result
    }

    /// A cleaned copy for imported files: sensible thickness and row numbers.
    public func sanitized() -> KeyLines {
        var copy = self
        copy.thickness = thickness.isFinite ? min(max(thickness, 0), Self.thicknessRange.upperBound) : 2
        let allowed = KeyboardGeometry.numberRowIndex...Self.maxRowIndex
        copy.rowGaps = Set(rowGaps.filter { allowed.contains($0) })
        copy.columnRows = Set(columnRows.filter { allowed.contains($0) })
        return copy
    }
}
