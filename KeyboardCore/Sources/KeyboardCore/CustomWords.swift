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

    public init() {}

    public var isEmpty: Bool { added.isEmpty && names.isEmpty }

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
        return true
    }

    public mutating func remove(_ word: String) {
        added.removeAll { $0.lowercased() == word.lowercased() }
        names.removeAll { $0.lowercased() == word.lowercased() }
    }

    /// Changes a word, keeping which list it is in. False, with nothing changed, when invalid.
    @discardableResult
    public mutating func replace(_ old: String, with new: String) -> Bool {
        guard let clean = Self.cleaned(new) else { return false }
        let oldKey = old.lowercased()
        let wasName = !added.contains { $0.lowercased() == oldKey }
        remove(old)
        remove(clean)
        if wasName { names = (names + [clean]).sorted() } else { added.append(clean) }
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
    /// Returns how many were added and how many were not valid.
    public mutating func importWords(_ data: Data) -> (added: Int, skipped: Int) {
        var found: [String] = []
        if let file = try? JSONDecoder().decode(CustomWords.self, from: data) {
            found = file.added + file.names
        } else if let text = String(data: data, encoding: .utf8), !text.hasPrefix("{") {
            found = text.split(whereSeparator: \.isNewline).map(String.init)
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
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
        return (new, skipped)
    }

    public mutating func removeNames() { names = [] }

    public mutating func removeAll() {
        added = []
        names = []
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
    public func load() -> CustomWords {
        guard let data = try? Data(contentsOf: fileURL), data.count <= CustomWords.maxBytes * 2,
              let words = try? JSONDecoder().decode(CustomWords.self, from: data) else { return CustomWords() }
        return words
    }

    public func save(_ words: CustomWords) throws {
        if words.isEmpty {
            if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
            return
        }
        try JSONEncoder().encode(words).write(to: fileURL,
                                              options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
