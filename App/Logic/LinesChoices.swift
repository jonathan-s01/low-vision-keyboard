import KeyboardCore

/// The choices the Lines editor offers, worked out from the layouts. Kept apart from the views so it can be tested.
enum LinesChoices {
    struct Choice: Hashable, Identifiable {
        /// The row the choice belongs to: for a gap, the row above it. The number row is -1.
        let row: Int
        let title: String
        var id: Int { row }
    }

    /// The most rows any page has, not counting the number row. Pages with fewer rows only show the lines they can.
    static func rowCount(context: KeyContext) -> Int {
        KeyCatalog.pages.filter { $0 != .emoji }
            .map { KeyCatalog.rowCount(page: $0, context: context) }.max() ?? 0
    }

    /// Each gap between two rows that some page has.
    static func gapChoices(context: KeyContext) -> [Choice] {
        var choices: [Choice] = []
        let rows = rowCount(context: context)
        if context.showsNumberRow {
            choices.append(Choice(row: KeyboardGeometry.numberRowIndex, title: "Under the number row"))
        }
        if rows >= 2 {
            for row in 0..<(rows - 1) {
                choices.append(Choice(row: row, title: "Between row \(row + 1) and row \(row + 2)"))
            }
        }
        return choices
    }

    /// Each row whose keys can have lines between them.
    static func rowChoices(context: KeyContext) -> [Choice] {
        var choices: [Choice] = []
        if context.showsNumberRow {
            choices.append(Choice(row: KeyboardGeometry.numberRowIndex, title: "Number row"))
        }
        for row in 0..<rowCount(context: context) {
            choices.append(Choice(row: row, title: "Row \(row + 1)"))
        }
        return choices
    }

    static func name(_ preset: KeyLines.Preset) -> String {
        switch preset {
        case .none: "No lines"
        case .underNumberRow: "Under the number row only"
        case .everyRow: "Between every row"
        case .grid: "Grid: around every key"
        case .custom: "Your own choice"
        }
    }

    static func detail(_ preset: KeyLines.Preset) -> String {
        switch preset {
        case .none: "Keys are separated only by the space between them."
        case .underNumberRow: "One line between the number row and the letters."
        case .everyRow: "A line across the keyboard between each pair of rows."
        case .grid: "Lines between every row and between every key."
        case .custom: "Set in Choose lines."
        }
    }

    /// Warns when the line colour is hard to see against the keyboard background. Nil when it is fine.
    static func contrastWarning(for theme: Theme) -> String? {
        guard !theme.lines.isEmpty else { return nil }
        let colour = (theme.lines.color ?? theme.base.text).composited(over: theme.keyboardBackground)
        let ratio = colour.contrastRatio(with: theme.keyboardBackground)
        guard ratio < 3 else { return nil }
        return "The lines have contrast \(ContrastWords.rounded(ratio)) to 1 against the keyboard background. 3 to 1 or more is easy to see."
    }

    /// Extra room the lines take, in plain words. Nil when the keys' own spacing is enough.
    static func widenedNote(for theme: Theme) -> String? {
        guard theme.effectiveKeySpacing > theme.keySpacing else { return nil }
        return "Lines this thick need more room, so the space between keys is \(Int(theme.effectiveKeySpacing)) points on every page instead of \(Int(theme.keySpacing))."
    }
}
