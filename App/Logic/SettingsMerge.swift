import Foundation
import KeyboardCore

enum SettingsMerge {
    /// Takes the theme choices the keyboard made, and keeps everything else as it is,
    /// so unsaved edits in the app are not lost. When the person has just chosen a theme in the app and
    /// that is not saved yet, their choice stays.
    static func adoptingKeyboardChoices(from disk: KeyboardSettings, into current: KeyboardSettings,
                                        keepingAppThemeChoice: Bool = false) -> KeyboardSettings {
        guard !keepingAppThemeChoice else { return current }
        var result = current
        func exists(_ id: UUID) -> Bool { current.themes.contains { $0.id == id } }
        if exists(disk.activeThemeID) { result.activeThemeID = disk.activeThemeID }
        if let dark = disk.darkThemeID, exists(dark) { result.darkThemeID = dark }
        return result
    }

    /// What to write when the app saves. The keyboard may have chosen a theme since the app last read the
    /// file, so its choice is kept unless the edit being saved was the person choosing a theme.
    static func settingsToSave(_ current: KeyboardSettings, onDisk disk: KeyboardSettings?,
                               themeChoiceEdited: Bool) -> KeyboardSettings {
        guard let disk else { return current }
        return adoptingKeyboardChoices(from: disk, into: current, keepingAppThemeChoice: themeChoiceEdited)
    }

    /// True when an edit changed which theme is in use or which is used in dark mode.
    static func changesThemeChoice(from before: KeyboardSettings, to after: KeyboardSettings) -> Bool {
        changesThemeChoice(active: before.activeThemeID, dark: before.darkThemeID, to: after)
    }

    static func changesThemeChoice(active: UUID, dark: UUID?, to after: KeyboardSettings) -> Bool {
        active != after.activeThemeID || dark != after.darkThemeID
    }
}
