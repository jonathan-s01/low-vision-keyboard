import Foundation

/// Works for the number row too, whose index is negative.
private func isOdd(_ index: Int) -> Bool { index & 1 == 1 }

extension KeySelector {
    /// Positions count from 0, so `odd: false` matches the first row or column.
    public func matches(_ key: Key, at position: KeyPosition) -> Bool {
        // The emoji keyboard's parts are reached only by name, never by row, column, group or "all".
        if EmojiPart(keyID: key.id) != nil {
            if case .keys(let ids) = self { return ids.contains(key.id) }
            return false
        }
        switch self {
        case .all:
            return true
        case .row(let row):
            return position.row == row
        case .column(let column):
            return position.column == column
        case .alternatingRows(let odd):
            return isOdd(position.row) == odd
        case .alternatingColumns(let odd):
            return isOdd(position.column) == odd
        case .checkerboard(let odd):
            return isOdd((position.row + position.column)) == odd
        case .category(let category):
            return key.category == category
        case .keys(let ids):
            return ids.contains(key.id)
        case .actionReturn:
            return key.wantsAction
        }
    }

    /// The ids of every matching key, in layout order.
    public func keyIDs(in layout: KeyboardLayout) -> [String] {
        var ids: [String] = []
        for (row, keys) in layout.rows.enumerated() {
            for (column, key) in keys.enumerated() where matches(key, at: KeyPosition(row: row, column: column))
                || (self == .actionReturn && key.id == "return") {
                ids.append(key.id)
            }
        }
        return ids
    }

    /// A short name for a settings list. Rows and columns count from 1 here.
    public var title: String {
        switch self {
        case .all:
            return "All keys"
        case .row(let row):
            return row == KeyboardGeometry.numberRowIndex ? "Number row" : "Row \(row + 1)"
        case .column(let column):
            return "Column \(column + 1)"
        case .alternatingRows(let odd):
            return "Alternating rows, starting with row \(odd ? 2 : 1)"
        case .alternatingColumns(let odd):
            return "Alternating columns, starting with column \(odd ? 2 : 1)"
        case .checkerboard(let odd):
            return odd ? "Checkerboard B" : "Checkerboard A"
        case .category(let category):
            switch category {
            case .vowel: return "Vowels"
            case .consonant: return "Consonants"
            case .number: return "Numbers"
            case .punctuation: return "Punctuation"
            case .action: return "Action keys"
            case .space: return "Space bar"
            }
        case .actionReturn:
            return "Return key for Go, Search, Send and so on"
        case .keys(let ids):
            let count = ids.count
            return count == 1 ? "1 chosen key" : "\(count) chosen keys"
        }
    }
}
