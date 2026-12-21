import Foundation

/// Words the person wants swipe typing and autocorrect to know: ones they add, and names taken
/// from their contacts when they ask. Nothing comes with the app, and typed text is never added.
public struct CustomWords: Codable, Hashable, Sendable {
    public static let maxWords = 5000
    public static let wordLength = 2...30
    public static let maxBytes = 512 * 1024

    /// Added by hand.
    public private(set) var added: [String] = []
    /// Taken from contacts. Replaced as a whole on each import.
    public private(set) var names: [String] = []
    /// Contact names the person left out, so the next import leaves them unticked. Lowercase.
    public private(set) var excluded: [String] = []

    /// Which list a word is in.
    public enum Source: Sendable { case added, name }

    public init() {}

    private enum CodingKeys: String, CodingKey { case added, names, excluded }

    /// A file missing any list still reads: the missing list is empty.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        added = try container.decodeIfPresent([String].self, forKey: .added) ?? []
        names = try container.decodeIfPresent([String].self, forKey: .names) ?? []
        excluded = try container.decodeIfPresent([String].self, forKey: .excluded) ?? []
    }

    /// Lists from outside, such as a backup. Every word is cleaned, repeats are dropped and each list
    /// is cut at the size limit, the same as when words are added one at a time.
    public init(added: [String], names: [String], excluded: [String]) {
        var seen = Set<String>()
        self.added = Array(added.compactMap(Self.cleaned).filter { seen.insert($0.lowercased()).inserted }
            .prefix(Self.maxWords))
        seen = []
        self.names = Array(names.compactMap(Self.cleaned).filter { seen.insert($0.lowercased()).inserted }
            .prefix(Self.maxWords)).sorted()
        seen = []
        self.excluded = Array(excluded.compactMap(Self.cleaned).map { $0.lowercased() }
            .filter { seen.insert($0).inserted }.prefix(Self.maxWords)).sorted()
    }

    /// True when there are no words. A list of left out names still counts as something to keep, see `hasContent`.
    public var isEmpty: Bool { added.isEmpty && names.isEmpty }

    /// Words or left out names. A file with nothing else in it is kept, so the next import remembers the choices.
    public var hasContent: Bool { !isEmpty || !excluded.isEmpty }

    /// Every word once, ignoring capitals. A word added by hand wins over the same contact name.
    public var all: [String] {
        var seen = Set<String>()
        return (added + names).filter { seen.insert($0.lowercased()).inserted }
    }

    /// The word made valid, or nil: letters and apostrophes only, with at least one letter.
    public static func cleaned(_ word: String) -> String? {
        let text = word.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .precomposedStringWithCanonicalMapping
        guard wordLength.contains(text.count), text.contains(where: \.isLetter),
              text.allSatisfy({ $0 == "'" || ($0.isLetter && $0.unicodeScalars.allSatisfy { $0.value < 0x250 }) })
        else { return nil }
        return text
    }

    /// Adds a word by hand, or changes the capitals of one already added. False when it isn't valid.
    @discardableResult
    public mutating func add(_ word: String) -> Bool {
        guard let clean = Self.cleaned(word) else { return false }
        if let index = added.firstIndex(where: { $0.lowercased() == clean.lowercased() }) {
            added[index] = clean
        } else {
            guard added.count < Self.maxWords else { return false }
            added.append(clean)
        }
        excluded.removeAll { $0 == clean.lowercased() }
        return true
    }

    /// Removes a word from one list, or from both when `source` is nil. A removed contact name is
    /// remembered in `excluded`, so updating from contacts doesn't bring it back.
    public mutating func remove(_ word: String, from source: Source? = nil) {
        let key = word.lowercased()
        if source != .name { added.removeAll { $0.lowercased() == key } }
        if source != .added, names.contains(where: { $0.lowercased() == key }) {
            names.removeAll { $0.lowercased() == key }
            if !excluded.contains(key), excluded.count < Self.maxWords { excluded = (excluded + [key]).sorted() }
        }
    }

    /// Changes a word, keeping which list it is in. `source` says which list the word was picked from;
    /// nil means the one that has it. False, with nothing changed, when invalid.
    @discardableResult
    public mutating func replace(_ old: String, with new: String, in source: Source? = nil) -> Bool {
        guard let clean = Self.cleaned(new) else { return false }
        let oldKey = old.lowercased(), newKey = clean.lowercased()
        let toNames: Bool
        switch source {
        case .added: toNames = false
        case .name: toNames = true
        case nil: toNames = !added.contains { $0.lowercased() == oldKey }
        }
        remove(old, from: source)
        // Only a changed spelling is left out. New capitals on the same name are not.
        if oldKey == newKey { excluded.removeAll { $0 == oldKey } }
        remove(clean, from: source ?? (toNames ? .name : .added))
        excluded.removeAll { $0 == newKey }
        if toNames { names = (names + [clean]).sorted() } else { added.append(clean) }
        return true
    }

    /// Keeps the ticked names and remembers the others.
    public mutating func setChosenNames(_ found: [String], leftOut: Set<String>) {
        names = found.filter { !leftOut.contains($0.lowercased()) }
        excluded = leftOut.sorted()
    }

    /// Full names split into single words, without repeats, sorted.
    public static func nameWords(from fullNames: [String]) -> [String] {
        var copy = CustomWords()
        copy.setNames(from: fullNames)
        return copy.names
    }

    /// A file the person can keep or import again. It holds every word.
    public func exported() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    /// Adds the words in a saved file, or in a plain text file with one word on each line.
    /// Returns how many were added and how many were not valid. `recognised` is false when the file is
    /// neither a saved list nor plain text, so nothing was read from it.
    public mutating func importWords(_ data: Data) -> (added: Int, skipped: Int, recognised: Bool) {
        var found: [String] = []
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = text?.first, first == "{" || first == "[" {
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  object["added"] is [Any] || object["names"] is [Any],
                  let file = try? JSONDecoder().decode(CustomWords.self, from: data) else { return (0, 0, false) }
            found = file.added + file.names
        } else if let text {
            found = text.split(whereSeparator: \.isNewline).map(String.init)
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        } else {
            return (0, 0, false)
        }
        var known = Set(all.map { $0.lowercased() })
        var new = 0, skipped = 0
        for word in found {
            guard let clean = Self.cleaned(word) else { skipped += 1; continue }
            if !known.contains(clean.lowercased()), add(clean) {
                known.insert(clean.lowercased())
                new += 1
            }
        }
        return (new, skipped, true)
    }

    /// Removes every contact name, and forgets which ones were left out.
    public mutating func removeNames() {
        names = []
        excluded = []
    }

    public mutating func removeAll() {
        added = []
        names = []
        excluded = []
    }

    /// Splits full names into words and keeps them as the contact names, replacing the earlier ones.
    public mutating func setNames(from fullNames: [String]) {
        var seen = Set<String>()
        var result: [String] = []
        for full in fullNames {
            for part in full.split(whereSeparator: { $0.isWhitespace || "-,()/.&\"".contains($0) }) {
                guard var word = Self.cleaned(String(part)) else { continue }
                if word == word.lowercased() || word == word.uppercased() {
                    word = word.prefix(1).uppercased() + word.dropFirst().lowercased()
                }
                if result.count < Self.maxWords, seen.insert(word.lowercased()).inserted { result.append(word) }
            }
        }
        names = result.sorted()
    }
}

/// Keeps the words in one small file in the shared container: the app writes it, the keyboard reads it.
public struct CustomWordsStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// Nil when the app group isn't available to this build.
    public static func shared() -> CustomWordsStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            .map { CustomWordsStore(fileURL: $0.appendingPathComponent("my-words.json")) }
    }

    /// Empty when nothing is saved or the file can't be read.
    public func load() -> CustomWords { read().value ?? CustomWords() }

    /// Says whether the file is missing, fine, damaged, or only unreadable for now.
    public func read() -> ListFile<CustomWords> {
        ListFileReading.read(fileURL, maxBytes: CustomWords.maxBytes * 2) {
            try? JSONDecoder().decode(CustomWords.self, from: $0)
        }
    }

    /// Keeps a copy of a damaged file. Returns the copy's name, or nil when it could not be copied.
    public func keepCopyOfDamagedFile() -> String? {
        ListFileReading.keepCopy(of: fileURL, called: "my-words")
    }

    public func save(_ words: CustomWords) throws {
        if !words.hasContent {
            if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
            return
        }
        try ListFileReading.write(JSONEncoder().encode(words), to: fileURL)
    }
}
