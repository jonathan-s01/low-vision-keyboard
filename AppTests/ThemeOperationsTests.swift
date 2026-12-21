import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class ThemeOperationsTests: XCTestCase {
    func testNeverDeletesLastTheme() {
        var settings = KeyboardSettings(themes: [Theme.starters[0]])
        XCTAssertFalse(ThemeOperations.delete(Theme.starters[0].id, from: &settings))
        XCTAssertEqual(settings.themes.count, 1)
    }

    func testDeletingDarkThemeTurnsItOff() {
        var settings = KeyboardSettings()
        settings.darkThemeID = Theme.starters[1].id
        XCTAssertTrue(ThemeOperations.delete(Theme.starters[1].id, from: &settings))
        XCTAssertNil(settings.darkThemeID)
    }

    func testDeletingActiveThemeMovesActive() {
        var settings = KeyboardSettings()
        let active = settings.activeThemeID
        ThemeOperations.delete(active, from: &settings)
        XCTAssertNotEqual(settings.activeThemeID, active)
        XCTAssertTrue(settings.themes.contains { $0.id == settings.activeThemeID })
    }

    func testRestoreStartersLeavesCustomThemes() {
        var settings = KeyboardSettings()
        var custom = Theme.starters[0]
        custom.id = UUID()
        custom.name = "Mine"
        settings.themes.append(custom)
        settings.themes.removeAll { $0.id == Theme.starters[2].id }
        settings.themes[0].name = "Changed"
        ThemeOperations.restoreStarters(in: &settings)
        XCTAssertEqual(settings.themes.first { $0.id == Theme.starters[0].id }?.name, Theme.starters[0].name)
        XCTAssertNotNil(settings.themes.first { $0.id == Theme.starters[2].id })
        XCTAssertEqual(settings.themes.first { $0.id == custom.id }, custom)
    }

    func testDarkThemeSwitch() {
        var settings = KeyboardSettings()
        ThemeOperations.setUsesDarkTheme(true, in: &settings)
        XCTAssertNotNil(settings.darkThemeID)
        XCTAssertNotEqual(settings.darkThemeID, settings.activeThemeID)
        ThemeOperations.setUsesDarkTheme(false, in: &settings)
        XCTAssertNil(settings.darkThemeID)
    }

    func testTidyRemovesMissingDarkTheme() {
        var settings = KeyboardSettings()
        settings.darkThemeID = UUID()
        ThemeOperations.tidy(&settings)
        XCTAssertNil(settings.darkThemeID)
    }

    func testAdoptingKeyboardChoicesKeepsEdits() {
        var current = KeyboardSettings()
        current.typing.emojiSize = 60
        var disk = KeyboardSettings()
        disk.activeThemeID = Theme.starters[2].id
        disk.typing.emojiSize = 30
        let merged = SettingsMerge.adoptingKeyboardChoices(from: disk, into: current)
        XCTAssertEqual(merged.activeThemeID, Theme.starters[2].id)
        XCTAssertEqual(merged.typing.emojiSize, 60)
        disk.activeThemeID = UUID()
        XCTAssertEqual(SettingsMerge.adoptingKeyboardChoices(from: disk, into: current).activeThemeID,
                       current.activeThemeID)
    }

    func testMovingThemesChangesOrderOnly() {
        var settings = KeyboardSettings()
        settings.darkThemeID = settings.themes[1].id
        let ids = settings.themes.map(\.id)
        let active = settings.activeThemeID
        ThemeOperations.moveThemes(from: IndexSet(integer: 0), to: 3, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id), [ids[1], ids[2], ids[0]] + ids.dropFirst(3))
        XCTAssertEqual(Set(settings.themes.map(\.id)), Set(ids))
        XCTAssertEqual(settings.activeThemeID, active)
        XCTAssertEqual(settings.darkThemeID, ids[1])
        ThemeOperations.moveThemes(from: IndexSet(integer: 2), to: 0, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id), ids)
    }

    func testMovingOneStepUpAndDown() {
        var settings = KeyboardSettings()
        let ids = settings.themes.map(\.id)
        ThemeOperations.moveThemes(from: IndexSet(integer: 1), to: 0, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id).prefix(2), [ids[1], ids[0]])
        ThemeOperations.moveThemes(from: IndexSet(integer: 0), to: 2, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id), ids)
    }

    func testMovingThemesIgnoresBadOffsets() {
        var settings = KeyboardSettings()
        let ids = settings.themes.map(\.id)
        ThemeOperations.moveThemes(from: IndexSet(integer: 99), to: 0, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id), ids)
        ThemeOperations.moveThemes(from: IndexSet(integer: 0), to: 999, in: &settings)
        XCTAssertEqual(settings.themes.map(\.id), Array(ids.dropFirst()) + [ids[0]])
    }
}
