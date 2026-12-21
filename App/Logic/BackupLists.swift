import Foundation
import KeyboardCore

/// Puts My words and My typo fixes from a backup in place, and takes them back for Undo restore.
enum BackupLists {
    /// The lists as they were. Nil for a list that wasn't replaced.
    struct Snapshot {
        var myWords: CustomWords?
        var typoFixes: PersonalCorrections?
    }

    /// Replaces the lists the file has. A list the file lacks is not touched. A list that is damaged or
    /// can't be read now is not replaced either, so nothing the person has is lost. Returns what to
    /// bring back on undo, and notes for the person.
    static func apply(_ result: BackupFile.RestoreResult, words: CustomWordsStore?,
                      fixes: PersonalCorrectionsStore?) -> (previous: Snapshot, notes: [String]) {
        var previous = Snapshot()
        var notes: [String] = []
        if let incoming = result.myWords {
            if let store = words {
                switch store.read() {
                case .missing, .loaded:
                    let before = store.read().value ?? CustomWords()
                    do {
                        try store.save(incoming)
                        previous.myWords = before
                    } catch {
                        notes.append("My words could not be saved, so they were not restored.")
                    }
                case .damaged, .unavailable:
                    notes.append("Your saved My words can't be read right now, so they were not replaced.")
                }
            } else {
                notes.append("In this build, My words can't be saved, so they were not restored.")
            }
        }
        if let incoming = result.typoFixes {
            if let store = fixes {
                switch store.read() {
                case .missing, .loaded:
                    let before = store.read().value ?? PersonalCorrections()
                    do {
                        try store.save(incoming)
                        previous.typoFixes = before
                    } catch {
                        notes.append("My typo fixes could not be saved, so they were not restored.")
                    }
                case .damaged, .unavailable:
                    notes.append("Your saved My typo fixes can't be read right now, so they were not replaced.")
                }
            } else {
                notes.append("In this build, My typo fixes can't be saved, so they were not restored.")
            }
        }
        return (previous, notes)
    }

    /// Brings back what `apply` replaced. Returns notes when a list could not be written.
    static func undo(_ previous: Snapshot, words: CustomWordsStore?, fixes: PersonalCorrectionsStore?) -> [String] {
        var notes: [String] = []
        if let list = previous.myWords {
            do { try words?.save(list) } catch { notes.append("My words could not be put back.") }
        }
        if let list = previous.typoFixes {
            do { try fixes?.save(list) } catch { notes.append("My typo fixes could not be put back.") }
        }
        return notes
    }
}
