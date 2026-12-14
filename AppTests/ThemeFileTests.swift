import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class ThemeFileTests: XCTestCase {
    func testRoundTripGivesNewID() throws {
        let theme = Theme.starters[4]
        let result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        XCTAssertNotEqual(result.theme.id, theme.id)
        XCTAssertEqual(result.theme.name, theme.name)
        XCTAssertEqual(result.theme.rules.count, theme.rules.count)
        XCTAssertNotEqual(result.theme.rules.first?.id, theme.rules.first?.id)
        XCTAssertEqual(result.theme.rules.first?.style, theme.rules.first?.style)
    }

    func testTooLarge() {
        let data = Data(repeating: 0x20, count: ThemeFile.maxBytes + 1)
        XCTAssertThrowsError(try ThemeFile.importTheme(from: data)) {
            XCTAssertEqual($0 as? ThemeFile.ImportError, .tooLarge)
        }
    }

    func testNotATheme() {
        for text in ["", "hello", "{}", "[1,2]", #"{"format":"other","version":1}"#] {
            XCTAssertThrowsError(try ThemeFile.importTheme(from: Data(text.utf8)), text) {
                XCTAssertEqual($0 as? ThemeFile.ImportError, .notAThemeFile)
            }
        }
    }

    func testClampsNumbersNamesAndRules() throws {
        let wild = RGBAColor(red: 5, green: -2, blue: 0.5, alpha: 9)
        var theme = Theme.starters[0]
        theme.name = "  " + String(repeating: "x", count: 500) + "\n"
        theme.base = ResolvedKeyStyle(background: wild, border: wild, borderWidth: 99, text: wild,
                                      fontWeight: .bold, fontScale: 50, cornerRadius: -4)
        theme.rules = (0..<300).map { _ in
            StyleRule(selector: .row(9999), style: KeyStyle(borderWidth: -3, fontScale: 0, cornerRadius: 900))
        }
        let result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        let t = result.theme
        XCTAssertLessThanOrEqual(t.name.count, ThemeFile.maxNameLength)
        XCTAssertEqual(t.rules.count, ThemeFile.maxRules)
        XCTAssertEqual(t.base.borderWidth, 8)
        XCTAssertEqual(t.base.fontScale, 2)
        XCTAssertEqual(t.base.cornerRadius, 0)
        XCTAssertEqual(t.base.background, RGBAColor(red: 1, green: 0, blue: 0.5, alpha: 1))
        XCTAssertEqual(t.rules[0].style.borderWidth, 0)
        XCTAssertEqual(t.rules[0].style.fontScale, 0.5)
        XCTAssertEqual(t.rules[0].style.cornerRadius, 40)
        XCTAssertEqual(t.rules[0].selector, .row(20))
        XCTAssertFalse(result.notes.isEmpty)
    }

    func testEmptyNameGetsDefault() {
        var theme = Theme.starters[0]
        theme.name = "   "
        XCTAssertEqual(ThemeFile.sanitized(theme).theme.name, "Imported theme")
    }

    func testImportNeverReplaces() throws {
        var settings = KeyboardSettings()
        let before = settings.themes
        let result = try ThemeFile.importTheme(from: ThemeFile.export(settings.themes[0]))
        ThemeOperations.add(result.theme, to: &settings)
        XCTAssertEqual(Array(settings.themes.prefix(before.count)), before)
        XCTAssertEqual(settings.themes.count, before.count + 1)
    }

    func testFileName() {
        var theme = Theme.starters[0]
        theme.name = "A/B: c"
        XCTAssertEqual(ThemeFile.fileName(for: theme), "A-B- c.json")
    }
}
