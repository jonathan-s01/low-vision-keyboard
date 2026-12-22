import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

struct KeyLinesTests {
    let size = CGSize(width: 430, height: 320)

    func geometry(_ layout: KeyboardLayout, number: Bool = false, spacing: Double = 6, gap: Double = 0,
                  matching letters: KeyboardLayout? = nil) -> KeyboardGeometry {
        KeyboardGeometry(layout: layout, size: size, spacing: spacing, showsNumberRow: number,
                         numberRowGap: gap, matching: letters)
    }

    func horizontal(_ rects: [CGRect]) -> [CGRect] { rects.filter { $0.width > $0.height * 10 }.sorted { $0.minY < $1.minY } }

    @Test func noLinesDrawNothing() {
        #expect(KeyLines().rects(in: geometry(.letters), numberRowGap: 0).isEmpty)
        #expect(KeyLines(rowGaps: [0], thickness: 0).rects(in: geometry(.letters), numberRowGap: 0).isEmpty)
    }

    @Test func everyRowGivesOneLineBetweenEachPairOfRows() {
        for layout in [KeyboardLayout.letters, .numbers, .symbols] {
            var lines = KeyLines(); lines.apply(.everyRow)
            let g = geometry(layout, matching: layout.page == .letters ? nil : .letters)
            #expect(horizontal(lines.rects(in: g, numberRowGap: 0)).count == layout.rows.count - 1)
        }
        var lines = KeyLines(); lines.apply(.everyRow)
        #expect(horizontal(lines.rects(in: geometry(.letters, number: true), numberRowGap: 0)).count == KeyboardLayout.letters.rows.count)
    }

    @Test func chosenGapsOnlyDrawThoseLinesOnEachPage() {
        let lines = KeyLines(rowGaps: [0, 2])
        let letters = geometry(.letters)
        let rects = horizontal(lines.rects(in: letters, numberRowGap: 0))
        #expect(rects.count == 2)
        func bottom(_ row: Int) -> CGFloat { letters.keys.filter { $0.position.row == row }.map(\.frame.maxY).max()! }
        #expect(rects[0].midY > bottom(0) && rects[0].midY < bottom(0) + 6)
        #expect(rects[1].midY > bottom(2) && rects[1].midY < bottom(2) + 6)
        // The last row has nothing under it, so a line for it is ignored.
        #expect(KeyLines(rowGaps: [KeyboardLayout.letters.rows.count - 1]).rects(in: letters, numberRowGap: 0).isEmpty)
    }

    @Test func numberRowLineSitsInTheMiddleOfItsGapAsBefore() {
        let g = geometry(.letters, number: true, spacing: 4, gap: 12)
        let lines = KeyLines(migrating: NumberRowDivider(isOn: true, color: nil, thickness: 2))
        let rects = lines.rects(in: g, numberRowGap: 12)
        #expect(rects.count == 1)
        #expect(abs(Double(rects[0].midY) - (g.dividerY ?? -1)) < 0.001)
        #expect(rects[0].height == 2 && rects[0].width == size.width && rects[0].minX == 0)
        #expect(lines.preset == .underNumberRow)
        #expect(lines.requiredSpacing == nil)
    }

    @Test func oldStyleLineIsNeverThickerThanTheNumberRowGap() {
        let g = geometry(.letters, number: true, spacing: 4, gap: 3)
        let rects = KeyLines(migrating: NumberRowDivider(isOn: true, color: nil, thickness: 8)).rects(in: g, numberRowGap: 3)
        #expect(rects[0].height == 3)
    }

    @Test func columnLinesFallBetweenKeysOfTheChosenRows() {
        let g = geometry(.letters)
        let all = KeyLines(columns: .all).rects(in: g, numberRowGap: 0)
        let expected = KeyboardLayout.letters.rows.reduce(0) { $0 + $1.count - 1 }
        #expect(all.count == expected)
        let chosen = KeyLines(columns: .chosenRows, columnRows: [1]).rects(in: g, numberRowGap: 0)
        #expect(chosen.count == KeyboardLayout.letters.rows[1].count - 1)
        #expect(KeyLines(columns: .chosenRows).isEmpty)
    }

    @Test func gridIsRowLinesAndKeyLines() {
        var lines = KeyLines(); lines.apply(.grid)
        #expect(lines.preset == .grid)
        let rects = lines.rects(in: geometry(.letters), numberRowGap: 0)
        #expect(horizontal(rects).count == KeyboardLayout.letters.rows.count - 1)
        #expect(rects.count > KeyboardLayout.letters.rows.count)
    }

    @Test func lineNeverOverlapsAKeyFrame() {
        var grid = KeyLines(thickness: 8); grid.apply(.grid)
        for layout in [KeyboardLayout.letters, .numbers, .symbols] {
            for number in [false, true] where number == false || layout.page == .letters {
                for spacing in [0.0, 2, 6, 12] {
                    let theme = Theme(name: "t", keyboardBackground: .black, base: Theme.starters[0].base,
                                      keySpacing: spacing)
                    var lines = grid
                    let used = max(spacing, lines.requiredSpacing ?? 0)
                    _ = theme
                    lines.thickness = 8
                    let g = geometry(layout, number: number, spacing: used, gap: 5,
                                     matching: layout.page == .letters ? nil : .letters)
                    for rect in lines.rects(in: g, numberRowGap: 5) {
                        for key in g.keys {
                            let overlap = rect.intersection(key.frame)
                            #expect(overlap.isNull || overlap.width < 0.001 || overlap.height < 0.001)
                        }
                    }
                }
            }
        }
    }

    @Test func tooThinASpacingClipsTheLineInsteadOfCoveringKeys() {
        var lines = KeyLines(thickness: 8); lines.apply(.grid)
        lines.thickness = 8
        let g = geometry(.letters, spacing: 2)
        let rects = lines.rects(in: g, numberRowGap: 0)
        #expect(!rects.isEmpty)
        #expect(rects.allSatisfy { min($0.width, $0.height) <= 2.001 })
    }

    @Test func customLayoutsWithUnevenRowsAreCountedOnThePageShown() {
        let layout = KeyboardLayout(page: .letters, rows: [
            Array(KeyboardLayout.letters.rows[0].prefix(3)),
            Array(KeyboardLayout.letters.rows[1].prefix(5)),
            [KeyboardLayout.letters.rows[3][0]],
        ])
        let g = KeyboardGeometry(layout: layout, size: size, spacing: 6)
        var grid = KeyLines(); grid.apply(.grid)
        let rects = grid.rects(in: g, numberRowGap: 0)
        #expect(horizontal(rects).count == 2)
        #expect(rects.count - 2 == 2 + 4)
        #expect(KeyLines(rowGaps: [1]).rects(in: g, numberRowGap: 0).count == 1)
        #expect(KeyLines(rowGaps: [2]).rects(in: g, numberRowGap: 0).isEmpty)
    }

    @Test func presetsRoundTrip() {
        for preset in [KeyLines.Preset.none, .underNumberRow, .everyRow, .grid] {
            var lines = KeyLines(color: .white, thickness: 5)
            lines.apply(preset)
            #expect(lines.preset == preset)
            #expect(lines.color == .white && lines.thickness == 5)
        }
        #expect(KeyLines(rowGaps: [0, 2]).preset == .custom)
        #expect(KeyLines(columns: .all).preset == .custom)
    }

    @Test func widensTheSpacingOnlyWhenNeeded() {
        var theme = Theme.starters[0]
        theme.keySpacing = 4
        theme.lines = KeyLines(migrating: NumberRowDivider(isOn: true, color: nil, thickness: 8))
        #expect(theme.effectiveKeySpacing == 4)
        theme.lines = KeyLines(allRowGaps: true, thickness: 8)
        #expect(theme.effectiveKeySpacing == 8)
        theme.lines = KeyLines(allRowGaps: true, thickness: 2)
        #expect(theme.effectiveKeySpacing == 4)
        theme.lines = KeyLines()
        #expect(theme.effectiveKeySpacing == 4)
    }
}

struct KeyLinesMigrationTests {
    @Test func oldThemeWithNumberRowLineKeepsIt() throws {
        var theme = Theme.starters[0]
        theme.lines = KeyLines(migrating: NumberRowDivider(isOn: true, color: .white, thickness: 3))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(theme)) as! [String: Any]
        json["lines"] = nil // a file from before lines existed
        let old = try JSONDecoder().decode(Theme.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.lines == KeyLines(rowGaps: [-1], color: .white, thickness: 3))
        #expect(old.numberRowDivider == NumberRowDivider(isOn: true, color: .white, thickness: 3))
    }

    @Test func oldThemeWithoutAnyLineHasNone() throws {
        let theme = Theme.starters[0]
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(theme)) as! [String: Any]
        json["lines"] = nil
        json["numberRowDivider"] = nil
        let old = try JSONDecoder().decode(Theme.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.lines.isEmpty)
    }

    @Test func newFilesStillWriteTheOldNumberRowKey() throws {
        var theme = Theme.starters[0]
        theme.lines = KeyLines(allRowGaps: true, columns: .all, color: .white, thickness: 5)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(theme)) as! [String: Any]
        let divider = json["numberRowDivider"] as! [String: Any]
        #expect(divider["isOn"] as? Bool == true)
        #expect(json["lines"] != nil)
        let back = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(theme))
        #expect(back == theme)
    }

    @Test func partialOrUnknownLinesDecodeToDefaults() throws {
        let lines = try JSONDecoder().decode(KeyLines.self, from: Data(#"{"columns":"zigzag","rowGaps":[1]}"#.utf8))
        #expect(lines.columns == .none && lines.rowGaps == [1] && lines.thickness == 2)
    }

    @Test func sanitizedKeepsImportedValuesInRange() {
        let lines = KeyLines(rowGaps: [-5, 0, 9999], columns: .chosenRows, columnRows: [1, 500], thickness: 99).sanitized()
        #expect(lines.thickness == 8 && lines.rowGaps == [0] && lines.columnRows == [1])
        #expect(KeyLines(thickness: .nan).sanitized().thickness == 2)
    }
}
