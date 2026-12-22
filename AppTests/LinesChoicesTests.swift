import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class LinesChoicesTests: XCTestCase {
    func testGapChoicesCountRowsAndOfferTheNumberRowOnlyWhenItIsOn() {
        let plain = LinesChoices.gapChoices(context: KeyContext())
        XCTAssertEqual(plain.first?.row, 0)
        XCTAssertEqual(plain.count, LinesChoices.rowCount(context: KeyContext()) - 1)
        let withNumbers = LinesChoices.gapChoices(context: KeyContext(showsNumberRow: true))
        XCTAssertEqual(withNumbers.first?.row, KeyboardGeometry.numberRowIndex)
        XCTAssertEqual(withNumbers.first?.title, "Under the number row")
        XCTAssertEqual(withNumbers.count, plain.count + 1)
    }

    func testRowChoicesNameRowsFromOne() {
        let rows = LinesChoices.rowChoices(context: KeyContext(showsNumberRow: true))
        XCTAssertEqual(rows.map(\.title).prefix(3), ["Number row", "Row 1", "Row 2"])
    }

    func testContrastWarningOnlyWhenLinesAreFaint() {
        var theme = Theme.starters[0]
        XCTAssertNil(LinesChoices.contrastWarning(for: theme))
        theme.lines = KeyLines(allRowGaps: true, color: theme.keyboardBackground)
        XCTAssertNotNil(LinesChoices.contrastWarning(for: theme))
        theme.lines = KeyLines(allRowGaps: true, color: nil)
        XCTAssertNil(LinesChoices.contrastWarning(for: theme))
    }

    func testWidenedNoteOnlyWhenSpacingGrows() {
        var theme = Theme.starters[0]
        theme.keySpacing = 2
        theme.lines = KeyLines(allRowGaps: true, thickness: 6)
        XCTAssertNotNil(LinesChoices.widenedNote(for: theme))
        theme.lines = KeyLines(allRowGaps: true, thickness: 1)
        XCTAssertNil(LinesChoices.widenedNote(for: theme))
    }

    func testThemeFilesKeepLinesAndStayOpenableByOlderVersions() throws {
        var theme = Theme.starters[0]
        theme.lines = KeyLines(rowGaps: [0], columns: .chosenRows, columnRows: [1, 99999], color: .white, thickness: 20)
        let data = try ThemeFile.export(theme)
        let result = try ThemeFile.importTheme(from: data)
        XCTAssertEqual(result.theme.lines, KeyLines(rowGaps: [0], columns: .chosenRows, columnRows: [1], color: .white, thickness: 8))
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("numberRowDivider"))
    }
}
