import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class SettingsMergeTests: XCTestCase {
    private func settings(active: Int, dark: Int? = nil) -> KeyboardSettings {
        var s = KeyboardSettings()
        s.activeThemeID = s.themes[active].id
        s.darkThemeID = dark.map { s.themes[$0].id }
        return s
    }

    func testKeyboardChoiceSurvivesASaveOfOtherEdits() {
        var app = settings(active: 0)
        app.typing.swipeTrailWidth = 12
        var disk = app
        disk.activeThemeID = disk.themes[1].id
        let written = SettingsMerge.settingsToSave(app, onDisk: disk, themeChoiceEdited: false)
        XCTAssertEqual(written.activeThemeID, disk.themes[1].id)
        XCTAssertEqual(written.typing.swipeTrailWidth, 12)
    }

    func testThePersonsOwnThemeChoiceWins() {
        let app = settings(active: 2)
        var disk = app
        disk.activeThemeID = disk.themes[1].id
        XCTAssertEqual(SettingsMerge.settingsToSave(app, onDisk: disk, themeChoiceEdited: true), app)
        XCTAssertEqual(SettingsMerge.adoptingKeyboardChoices(from: disk, into: app, keepingAppThemeChoice: true), app)
    }

    func testNoFileOnDiskSavesAsIs() {
        let app = settings(active: 1)
        XCTAssertEqual(SettingsMerge.settingsToSave(app, onDisk: nil, themeChoiceEdited: false), app)
    }

    func testDetectsThemeChoiceEdits() {
        let before = settings(active: 0)
        var after = before
        XCTAssertFalse(SettingsMerge.changesThemeChoice(from: before, to: after))
        after.activeThemeID = after.themes[1].id
        XCTAssertTrue(SettingsMerge.changesThemeChoice(from: before, to: after))
        after = before
        after.darkThemeID = after.themes[1].id
        XCTAssertTrue(SettingsMerge.changesThemeChoice(from: before, to: after))
    }
}
