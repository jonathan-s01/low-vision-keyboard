import Foundation
import KeyboardCore

enum SettingsMerge {
    /// Takes the theme choices the keyboard made, and keeps everything else as it is,
    /// so unsaved edits in the app are not lost.
    static func adoptingKeyboardChoices(from disk: KeyboardSettings, into current: KeyboardSettings) -> KeyboardSettings {
        var result = current
        func exists(_ id: UUID) -> Bool { current.themes.contains { $0.id == id } }
        if exists(disk.activeThemeID) { result.activeThemeID = disk.activeThemeID }
        if let dark = disk.darkThemeID, exists(dark) { result.darkThemeID = dark }
        return result
    }
}
