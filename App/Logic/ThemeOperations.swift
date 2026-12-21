import Foundation
import KeyboardCore

/// Changes to the list of themes that don't need the screen.
enum ThemeOperations {
    /// Never removes the last theme. Turns dark mode theme off if it was the one removed.
    @discardableResult
    static func delete(_ id: UUID, from settings: inout KeyboardSettings) -> Bool {
        guard settings.themes.count > 1, settings.themes.contains(where: { $0.id == id }) else { return false }
        settings.themes.removeAll { $0.id == id }
        if settings.activeThemeID == id { settings.activeThemeID = settings.themes[0].id }
        if settings.darkThemeID == id { settings.darkThemeID = nil }
        return true
    }

    /// Resets starter themes and brings back deleted ones. Other themes stay as they are.
    static func restoreStarters(in settings: inout KeyboardSettings) {
        for starter in Theme.starters {
            if let index = settings.themes.firstIndex(where: { $0.id == starter.id }) {
                settings.themes[index] = starter
            } else {
                settings.themes.append(starter)
            }
        }
    }

    /// Makes sure the dark mode theme still exists.
    static func tidy(_ settings: inout KeyboardSettings) {
        if let id = settings.darkThemeID, !settings.themes.contains(where: { $0.id == id }) {
            settings.darkThemeID = nil
        }
    }

    /// Turns the dark mode theme on or off. On picks a theme other than the active one if there is one.
    static func setUsesDarkTheme(_ on: Bool, in settings: inout KeyboardSettings) {
        guard on else {
            settings.darkThemeID = nil
            return
        }
        guard settings.darkThemeID == nil else { return }
        settings.darkThemeID = (settings.themes.first { $0.id != settings.activeThemeID } ?? settings.activeTheme).id
    }

    /// Adds an imported theme at the end. It never replaces another theme.
    static func add(_ theme: Theme, to settings: inout KeyboardSettings) {
        settings.themes.append(theme)
    }

    /// Reorders the themes, with the meaning of `Array.move(fromOffsets:toOffset:)`: `destination`
    /// is the place to insert before. The active and dark mode themes are stored by id, so they
    /// stay the same themes.
    static func moveThemes(from source: IndexSet, to destination: Int, in settings: inout KeyboardSettings) {
        let moving = source.filter { settings.themes.indices.contains($0) }.sorted()
        guard !moving.isEmpty else { return }
        let items = moving.map { settings.themes[$0] }
        let before = moving.filter { $0 < destination }.count
        for index in moving.reversed() { settings.themes.remove(at: index) }
        settings.themes.insert(contentsOf: items, at: min(max(destination - before, 0), settings.themes.count))
    }
}
