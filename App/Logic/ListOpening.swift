import Foundation
import KeyboardCore

/// A list from a file in the shared container, ready for a page to show, and what to tell the person.
struct OpenedList<Value> {
    var value: Value
    /// Plain words for the top of the page, or nil when all is well.
    var notice: String?
    /// False when saving would write over a file that is only unreadable for now, or can't be kept,
    /// or when this build has nowhere to save.
    var canSave: Bool
}

enum ListOpening {
    static func noStorage(_ what: String) -> String {
        "In this build, \(what) can't be saved, because the app can't share it with the keyboard. What you change here is lost when you leave this page."
    }

    static func locked(_ what: String) -> String {
        "Your saved \(what) can't be read right now, perhaps because the phone has just restarted and is still locked. Nothing was changed. Unlock the phone, then open this page again. Changes are switched off until then."
    }

    static func damaged(_ what: String, copy: String?) -> (text: String, canSave: Bool) {
        if let copy {
            return ("Your saved \(what) couldn't be read. A copy was kept as \(copy). The list has started again, empty.", true)
        }
        return ("Your saved \(what) couldn't be read, and a copy could not be kept, so the file was left as it is. Changes are switched off.", false)
    }

    static func words(_ store: CustomWordsStore?) -> OpenedList<CustomWords> {
        guard let store else { return OpenedList(value: CustomWords(), notice: noStorage("My words"), canSave: false) }
        switch store.read() {
        case .missing: return OpenedList(value: CustomWords(), notice: nil, canSave: true)
        case .loaded(let value): return OpenedList(value: value, notice: nil, canSave: true)
        case .unavailable: return OpenedList(value: CustomWords(), notice: locked("words"), canSave: false)
        case .damaged:
            let result = damaged("words", copy: store.keepCopyOfDamagedFile())
            return OpenedList(value: CustomWords(), notice: result.text, canSave: result.canSave)
        }
    }

    static func fixes(_ store: PersonalCorrectionsStore?) -> OpenedList<PersonalCorrections> {
        guard let store else {
            return OpenedList(value: PersonalCorrections(), notice: noStorage("My typo fixes"), canSave: false)
        }
        switch store.read() {
        case .missing: return OpenedList(value: PersonalCorrections(), notice: nil, canSave: true)
        case .loaded(let value): return OpenedList(value: value, notice: nil, canSave: true)
        case .unavailable: return OpenedList(value: PersonalCorrections(), notice: locked("typo fixes"), canSave: false)
        case .damaged:
            let result = damaged("typo fixes", copy: store.keepCopyOfDamagedFile())
            return OpenedList(value: PersonalCorrections(), notice: result.text, canSave: result.canSave)
        }
    }
}
