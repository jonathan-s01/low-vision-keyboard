import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class StyleEditingTests: XCTestCase {
    let context = KeyContext()

    func testStarterThemesPassContrast() {
        for theme in Theme.starters {
            XCTAssertTrue(StyleEditing.issues(in: theme, context: context).isEmpty, theme.name)
        }
    }

    func testApplyUpdatesLastRuleWithSameSelector() {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(background: .white), to: .row(0), in: &theme)
        StyleEditing.apply(KeyStyle(text: .black), to: .row(0), in: &theme)
        XCTAssertEqual(theme.rules.count, 1)
        XCTAssertEqual(theme.rules[0].style.background, .white)
        XCTAssertEqual(theme.rules[0].style.text, .black)
    }

    func testApplyAppendsWhenSelectorIsNotLast() {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(borderWidth: 1), to: .row(0), in: &theme)
        StyleEditing.apply(KeyStyle(borderWidth: 2), to: .row(1), in: &theme)
        StyleEditing.apply(KeyStyle(borderWidth: 3), to: .row(0), in: &theme)
        XCTAssertEqual(theme.rules.count, 3)
        let key = KeyboardLayout.letters.rows[0][0]
        XCTAssertEqual(theme.style(for: key, at: KeyPosition(row: 0, column: 0)).borderWidth, 3)
    }

    func testFixTextColourUsesBlackOnLightFill() {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(background: .white, text: RGBAColor(red: 0.9, green: 0.9, blue: 0.9)),
                           to: .all, in: &theme)
        XCTAssertFalse(StyleEditing.issues(in: theme, context: context).isEmpty)
        let fixed = StyleEditing.fixedTextColour(theme, context: context)
        XCTAssertTrue(fixed.remaining.isEmpty)
    }

    func testFixTextColourReportsMidGrey() {
        var theme = Theme.starters[0]
        let grey = RGBAColor(red: 0.46, green: 0.46, blue: 0.46)
        StyleEditing.apply(KeyStyle(background: grey, text: grey), to: .all, in: &theme)
        let fixed = StyleEditing.fixedTextColour(theme, context: context)
        XCTAssertFalse(fixed.remaining.isEmpty)
    }

    func testFindabilityWarnsWhenFillAndBorderMatchBackground() {
        var theme = Theme.starters[0]
        let dark = RGBAColor(red: 0.05, green: 0.05, blue: 0.05)
        StyleEditing.apply(KeyStyle(background: dark, border: dark), to: .keys(["a"]), in: &theme)
        let issues = StyleEditing.findabilityIssues(in: theme, context: context)
        XCTAssertEqual(issues.map(\.entry.key.id), ["a"])
        XCTAssertTrue(StyleEditing.findabilityIssues(in: Theme.starters[0], context: context).isEmpty)
    }

    func testMixedValues() {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(borderWidth: 5), to: .row(0), in: &theme)
        let row = GroupValues(selector: .row(0), theme: theme, context: context)
        XCTAssertEqual(row.common(\.borderWidth), 5)
        let all = GroupValues(selector: .all, theme: theme, context: context)
        XCTAssertNil(all.common(\.borderWidth))
    }

    func testContrastWords() {
        XCTAssertEqual(ContrastWords.describe(12.64), "Contrast 12.6 to 1, easy to read")
        XCTAssertEqual(ContrastWords.rounded(6.99), "6.9")
        XCTAssertEqual(ContrastWords.verdict(2), "very hard to read")
    }

    func testArrangementChangesKeys() {
        let qwerty = KeyCatalog.all(context: KeyContext(arrangement: .qwerty))
        let wide = KeyCatalog.all(context: KeyContext(arrangement: .wide))
        XCTAssertNotEqual(qwerty, wide)
        XCTAssertEqual(KeyCatalog.rowCount(page: .letters, context: KeyContext(arrangement: .wide)), 6)
        XCTAssertLessThan(KeyCatalog.columnCount(page: .letters, context: KeyContext(arrangement: .wide)),
                          KeyCatalog.columnCount(page: .letters, context: KeyContext()))
        XCTAssertEqual(KeyCatalog.rowCount(page: .letters, context: KeyContext()), 4)
    }

    func testNumberRowEntries() {
        let rows = Set(KeyCatalog.entries(page: .letters, context: KeyContext(showsNumberRow: true)).map(\.position.row))
        XCTAssertTrue(rows.contains(KeyboardGeometry.numberRowIndex))
    }
}

final class BubbleStyleTests: XCTestCase {
    func testBubbleSettingsApplyThroughSelectors() {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(bubbleBackground: .white), to: .row(0), in: &theme)
        StyleEditing.apply(KeyStyle(bubbleScale: 1.5), to: .row(0), in: &theme)
        XCTAssertEqual(theme.rules.count, 1)
        let key = KeyboardLayout.letters.rows[0][0]
        XCTAssertEqual(theme.style(for: key, at: KeyPosition(row: 0, column: 0)).effectiveBubbleBackground, .white)
        XCTAssertEqual(theme.style(for: key, at: KeyPosition(row: 0, column: 0)).effectiveBubbleScale, 1.5)
        let other = KeyboardLayout.letters.rows[1][0]
        XCTAssertEqual(theme.style(for: other, at: KeyPosition(row: 1, column: 0)).effectiveBubbleScale, 1)
        XCTAssertTrue(StyleEditing.summary(of: theme.rules[0].style).contains("bubble size"))
    }

    func testBubbleSettingsSurviveThemeFiles() throws {
        var theme = Theme.starters[0]
        StyleEditing.apply(KeyStyle(bubbleText: .black, bubbleScale: 3), to: .all, in: &theme)
        let result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        XCTAssertEqual(result.theme.rules[0].style.bubbleText, .black)
        XCTAssertEqual(result.theme.rules[0].style.bubbleScale, 2)
    }
}

final class NumberRowThemeTests: XCTestCase {
    func testNumberRowSettingsSurviveThemeFiles() throws {
        var theme = Theme.starters[0]
        theme.numberRowGap = 99
        theme.lines = KeyLines(migrating: NumberRowDivider(isOn: true, color: .white, thickness: 20))
        let result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        XCTAssertEqual(result.theme.numberRowGap, 40)
        XCTAssertEqual(result.theme.numberRowDivider, NumberRowDivider(isOn: true, color: .white, thickness: 8))
    }
}

final class ThemeLookTests: XCTestCase {
    func testSpacingAndBubbleSizeSurviveThemeFilesAndAreClamped() throws {
        var theme = Theme.starters[0]
        theme.keySpacing = 7
        theme.bubbleSize = .large
        var result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        XCTAssertEqual(result.theme.keySpacing, 7)
        XCTAssertEqual(result.theme.bubbleSize, .large)
        theme.keySpacing = 99
        result = try ThemeFile.importTheme(from: ThemeFile.export(theme))
        XCTAssertEqual(result.theme.keySpacing, 12)
        theme.keySpacing = -5
        XCTAssertEqual(try ThemeFile.importTheme(from: ThemeFile.export(theme)).theme.keySpacing, 0)
        theme.keySpacing = .nan
        XCTAssertEqual(ThemeFile.sanitized(theme).theme.keySpacing, 4)
    }

    func testOlderThemeFilesGetTheStandardLook() throws {
        let data = try ThemeFile.export(Theme.starters[0])
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        var theme = object["theme"] as! [String: Any]
        theme["keySpacing"] = nil
        theme["bubbleSize"] = nil
        object["theme"] = theme
        let old = try JSONSerialization.data(withJSONObject: object)
        XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("keySpacing"))
        let result = try ThemeFile.importTheme(from: old)
        XCTAssertEqual(result.theme.keySpacing, 4)
        XCTAssertEqual(result.theme.bubbleSize, .medium)
        XCTAssertEqual(result.theme.base, Theme.starters[0].base)
    }
}
