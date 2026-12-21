import Foundation
import KeyboardCore
import Observation
import SwiftUI

/// One step of theme history.
struct ThemeSnapshot {
    let themeID: UUID
    let theme: Theme
}

@MainActor
@Observable
final class AppModel {
    private(set) var settings: KeyboardSettings
    /// True when the shared app group wasn't available and a private file is used.
    let usesFallbackStorage: Bool
    private(set) var saveFailed = false
    var recoveryNotice: String?

    private(set) var undoStack: [ThemeSnapshot] = []
    private(set) var redoStack: [ThemeSnapshot] = []
    private(set) var historyThemeID: UUID?

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var lastEditKey: String?
    @ObservationIgnored private var lastEditTime = Date.distantPast
    @ObservationIgnored private var gestureIsOpen = false
    /// True from an edit in the app until it is saved. Saving with nothing edited would write over what
    /// the keyboard saved, such as a theme it chose.
    @ObservationIgnored private var hasUnsavedEdits = false
    @ObservationIgnored private var themeChoiceUnsaved = false

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    init() {
        let shared = SettingsStore.shared()
        let store = shared ?? Self.fallbackStore()
        self.store = store
        usesFallbackStorage = shared == nil
        var loaded: KeyboardSettings?
        var notice: String?
        do {
            loaded = try store.load()
        } catch {
            notice = Self.keepCopy(of: store.fileURL)
        }
        var start = loaded ?? KeyboardSettings()
        let beforeTidy = start
        ThemeOperations.tidy(&start)
        settings = start
        recoveryNotice = notice
        // Write the starting settings so the keyboard has something to read.
        if loaded == nil || start != beforeTidy {
            hasUnsavedEdits = true
            saveNow()
        }
    }

    // MARK: Saving

    /// Writes the settings when the app has edits that are not saved. A failed save keeps them unsaved.
    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard hasUnsavedEdits else { return }
        let toSave = SettingsMerge.settingsToSave(settings, onDisk: try? store.load(),
                                                  themeChoiceEdited: themeChoiceUnsaved)
        do {
            try store.save(toSave)
            if toSave != settings { settings = toSave }
            hasUnsavedEdits = false
            themeChoiceUnsaved = false
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }

    /// Notes that settings changed in the app and are waiting to be saved.
    private func noteEdit(active: UUID, dark: UUID?) {
        hasUnsavedEdits = true
        if SettingsMerge.changesThemeChoice(active: active, dark: dark, to: settings) { themeChoiceUnsaved = true }
        scheduleSave()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { saveNow() }
        }
    }

    private static func fallbackStore() -> SettingsStore {
        let manager = FileManager.default
        let base = (try? manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                     appropriateFor: nil, create: true)) ?? manager.temporaryDirectory
        let folder = base.appendingPathComponent("AccessibleKeyboard", isDirectory: true)
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        return SettingsStore(fileURL: folder.appendingPathComponent("settings.json"))
    }

    private static func keepCopy(of file: URL) -> String {
        let name = "settings-unreadable-\(Int(Date().timeIntervalSince1970)).json"
        let copy = file.deletingLastPathComponent().appendingPathComponent(name)
        if (try? FileManager.default.copyItem(at: file, to: copy)) != nil {
            return "Your saved settings couldn't be read. A copy was kept as \(name). The app has started again with the standard settings."
        }
        return "Your saved settings couldn't be read, and a copy could not be kept. The app has started again with the standard settings."
    }

    // MARK: Settings

    func binding<Value>(_ keyPath: WritableKeyPath<KeyboardSettings, Value>) -> Binding<Value> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: {
                let active = self.settings.activeThemeID, dark = self.settings.darkThemeID
                self.settings[keyPath: keyPath] = $0
                self.noteEdit(active: active, dark: dark)
            })
    }

    func edit(_ change: (inout KeyboardSettings) -> Void) {
        let active = settings.activeThemeID, dark = settings.darkThemeID
        change(&settings)
        noteEdit(active: active, dark: dark)
    }

    // MARK: Themes

    func theme(_ id: UUID) -> Theme? {
        settings.themes.first { $0.id == id }
    }

    func setActiveTheme(_ id: UUID) {
        guard theme(id) != nil else { return }
        edit { $0.activeThemeID = id }
    }

    @discardableResult
    func duplicateTheme(_ id: UUID) -> UUID? {
        guard let index = settings.themes.firstIndex(where: { $0.id == id }) else { return nil }
        var copy = settings.themes[index]
        copy.id = UUID()
        copy.name = "\(copy.name) copy"
        copy.rules = copy.rules.map { StyleRule(selector: $0.selector, style: $0.style) }
        edit { $0.themes.insert(copy, at: index + 1) }
        return copy.id
    }

    func renameTheme(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = settings.themes.firstIndex(where: { $0.id == id }) else { return }
        edit { $0.themes[index].name = trimmed }
    }

    /// Never removes the last theme. Turns the dark mode theme off if it was the one removed.
    func deleteTheme(_ id: UUID) {
        guard settings.themes.count > 1 else { return }
        edit { ThemeOperations.delete(id, from: &$0) }
        undoStack.removeAll { $0.themeID == id }
        redoStack.removeAll { $0.themeID == id }
    }

    /// Reorders the themes. The active and dark mode themes are kept by id, so they don't change.
    /// The keyboard's own Themes list reads the same order.
    func moveTheme(from source: IndexSet, to destination: Int) {
        edit { ThemeOperations.moveThemes(from: source, to: destination, in: &$0) }
    }

    /// Resets the starter themes and brings back deleted ones. Other themes stay as they are.
    func restoreStarterThemes() {
        edit { ThemeOperations.restoreStarters(in: &$0) }
        clearHistory()
    }

    func setUsesDarkTheme(_ on: Bool) {
        edit { ThemeOperations.setUsesDarkTheme(on, in: &$0) }
    }

    func setDarkTheme(_ id: UUID) {
        guard theme(id) != nil else { return }
        edit { $0.darkThemeID = id }
    }

    /// Adds a theme from a file in one step. Returns a plain message for the person.
    func importTheme(from url: URL) -> String {
        do {
            let result = try ThemeFile.importTheme(from: FileReading.read(url, limit: ThemeFile.maxBytes))
            edit { ThemeOperations.add(result.theme, to: &$0) }
            let notes = result.notes.isEmpty ? "" : " " + result.notes.joined(separator: " ")
            return "Added the theme \(result.theme.name).\(notes)"
        } catch let error as ThemeFile.ImportError {
            return error.message
        } catch FileReading.Failure.tooLarge {
            return ThemeFile.ImportError.tooLarge.message
        } catch {
            return "That file could not be opened. Nothing was imported."
        }
    }

    // MARK: Backup

    /// The settings from before the last restore, kept so it can be undone.
    @ObservationIgnored private(set) var settingsBeforeRestore: KeyboardSettings?
    @ObservationIgnored private var listsBeforeRestore: BackupLists.Snapshot?
    private(set) var canUndoRestore = false

    /// Replaces the settings, and My words and My typo fixes when the backup has them. Returns notes for
    /// the person, such as a list that could not be restored.
    func applyRestore(_ restored: BackupFile.RestoreResult) -> [String] {
        settingsBeforeRestore = settings
        canUndoRestore = true
        clearHistory()
        settings = restored.settings
        hasUnsavedEdits = true
        themeChoiceUnsaved = true
        saveNow()
        let lists = BackupLists.apply(restored, words: CustomWordsStore.shared(), fixes: PersonalCorrectionsStore.shared())
        listsBeforeRestore = lists.previous
        return lists.notes
    }

    @discardableResult
    func undoRestore() -> [String] {
        guard let previous = settingsBeforeRestore else { return [] }
        settings = previous
        settingsBeforeRestore = nil
        canUndoRestore = false
        clearHistory()
        hasUnsavedEdits = true
        themeChoiceUnsaved = true
        saveNow()
        var notes: [String] = []
        if let lists = listsBeforeRestore {
            notes = BackupLists.undo(lists, words: CustomWordsStore.shared(), fixes: PersonalCorrectionsStore.shared())
        }
        listsBeforeRestore = nil
        return notes
    }

    /// Picks up theme choices the keyboard made, and keeps unsaved edits.
    func reloadKeyboardChoices() {
        guard let disk = try? store.load() else { return }
        let merged = SettingsMerge.adoptingKeyboardChoices(from: disk, into: settings,
                                                           keepingAppThemeChoice: themeChoiceUnsaved)
        if merged != settings { settings = merged }
    }

    // MARK: Theme edits and history

    /// `coalescing` joins quick edits with the same key into one undo step.
    func updateTheme(_ id: UUID, coalescing key: String? = nil, _ change: (inout Theme) -> Void) {
        guard let index = settings.themes.firstIndex(where: { $0.id == id }) else { return }
        let before = settings.themes[index]
        var theme = before
        change(&theme)
        guard theme != before else { return }
        let joins = key != nil && key == lastEditKey && undoStack.last?.themeID == id
            && (gestureIsOpen || Date().timeIntervalSince(lastEditTime) < 1)
        if !joins {
            undoStack.append(ThemeSnapshot(themeID: id, theme: before))
            if undoStack.count > 100 { undoStack.removeFirst() }
            redoStack.removeAll()
        }
        lastEditKey = key
        lastEditTime = Date()
        historyThemeID = id
        edit { $0.themes[index] = theme }
    }

    /// A slider drag calls this when the finger goes down.
    func beginGesture() {
        gestureIsOpen = true
        lastEditKey = nil
    }

    func endGesture() {
        gestureIsOpen = false
        lastEditKey = nil
    }

    func undo() {
        step(from: \.undoStack, to: \.redoStack)
    }

    func redo() {
        step(from: \.redoStack, to: \.undoStack)
    }

    private func step(from source: ReferenceWritableKeyPath<AppModel, [ThemeSnapshot]>,
                      to target: ReferenceWritableKeyPath<AppModel, [ThemeSnapshot]>) {
        guard let snapshot = self[keyPath: source].popLast(),
              let index = settings.themes.firstIndex(where: { $0.id == snapshot.themeID }) else { return }
        self[keyPath: target].append(ThemeSnapshot(themeID: snapshot.themeID, theme: settings.themes[index]))
        lastEditKey = nil
        edit { $0.themes[index] = snapshot.theme }
    }

    func clearHistory() {
        undoStack = []
        redoStack = []
        historyThemeID = nil
        lastEditKey = nil
    }

    /// Starts fresh history when a different theme is opened.
    func openEditor(for id: UUID) {
        if historyThemeID != id { clearHistory() }
        historyThemeID = id
    }

    // MARK: Favourite emoji

    @discardableResult
    func addFavouriteEmoji(_ emoji: String) -> Bool {
        var added = false
        edit { added = $0.favoriteEmoji.add(emoji) }
        return added
    }

    func removeFavouriteEmoji(at index: Int) {
        edit { $0.favoriteEmoji.remove(at: index) }
    }

    func moveFavouriteEmoji(from source: IndexSet, to destination: Int) {
        edit { $0.favoriteEmoji.move(fromOffsets: source, toOffset: destination) }
    }

    // MARK: Saved text

    func savedText(_ id: UUID) -> SavedText? {
        settings.savedText.first { $0.id == id }
    }

    func addSavedText() -> UUID {
        let item = SavedText(name: "", text: "")
        edit { $0.savedText.append(item) }
        return item.id
    }

    func updateSavedText(_ id: UUID, _ change: (inout SavedText) -> Void) {
        guard let index = settings.savedText.firstIndex(where: { $0.id == id }) else { return }
        edit { change(&$0.savedText[index]) }
    }

    func deleteSavedText(_ id: UUID) {
        edit { $0.savedText.removeAll { $0.id == id } }
    }

    func moveSavedText(from source: IndexSet, to destination: Int) {
        edit { $0.savedText.move(fromOffsets: source, toOffset: destination) }
    }
}
