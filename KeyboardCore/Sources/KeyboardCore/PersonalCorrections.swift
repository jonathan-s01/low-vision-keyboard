import Foundation

/// The person's own list of "typed this, meant that" pairs. The keyboard checks it before its
/// built-in one-mistake-away fixes, so habitual mistakes that are several letters off still get fixed.
/// Nothing here comes with the app: the list is the person's own, kept in the shared container.
public struct PersonalCorrections: Codable, Hashable, Sendable {
    public struct Pair: Codable, Hashable, Sendable, Identifiable {
        /// What gets typed, lowercase, letters and apostrophes only.
        public var typo: String
        /// What it becomes. Capitals are copied from the typed word, so "Teh" gives "The".
        public var intended: String
        /// Replace even when the typed word is itself in the dictionary. Off for imported pairs.
        public var overridesDictionary: Bool

        public var id: String { typo }

        public init(typo: String, intended: String, overridesDictionary: Bool = false) {
            self.typo = typo
            self.intended = intended
            self.overridesDictionary = overridesDictionary
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            typo = try c.decode(String.self, forKey: .typo)
            intended = try c.decode(String.self, forKey: .intended)
            overridesDictionary = try c.decodeIfPresent(Bool.self, forKey: .overridesDictionary) ?? false
        }

        enum Key: String, CodingKey { case typo, intended, overridesDictionary }
    }

    public enum Problem: Error, Equatable, Sendable {
        case tooLarge, notAList, tooMany
        public var message: String {
            switch self {
            case .tooLarge: return "That file is too big to be a list of corrections. Nothing was imported."
            case .notAList: return "That file is not a list of corrections. Nothing was imported."
            case .tooMany: return "That list has more than \(PersonalCorrections.maxPairs) pairs. Nothing was imported."
            }
        }
    }

    public struct ImportResult: Sendable {
        public var corrections: PersonalCorrections
        /// Entries that were not valid and were left out.
        public var skipped: Int
    }

    public static let maxBytes = 512 * 1024
    public static let maxPairs = 2000
    public static let typoLength = 2...30
    public static let intendedLength = 1...40
    public static let currentVersion = 1

    public private(set) var pairs: [Pair]

    private var lookup: [String: Pair]

    public init(pairs: [Pair] = []) {
        self.pairs = []
        self.lookup = [:]
        for pair in pairs { _ = add(pair) }
    }

    public var isEmpty: Bool { pairs.isEmpty }
    public var count: Int { pairs.count }

    // MARK: Editing

    /// A pair made valid, or nil when it can't be used: the typo must be letters and apostrophes only,
    /// and the intended text must differ from it and have no line breaks.
    public static func cleaned(_ pair: Pair) -> Pair? {
        let typo = pair.typo.trimmingCharacters(in: .whitespaces).lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
        let intended = pair.intended.trimmingCharacters(in: .whitespaces)
        guard typoLength.contains(typo.count), intendedLength.contains(intended.count),
              typo.allSatisfy({ ("a"..."z").contains($0) || $0 == "'" }),
              typo.contains(where: { ("a"..."z").contains($0) }),
              !intended.contains(where: { $0.isNewline || $0.unicodeScalars.contains { $0.properties.generalCategory == .control } }),
              intended.lowercased() != typo else { return nil }
        return Pair(typo: typo, intended: intended, overridesDictionary: pair.overridesDictionary)
    }

    /// Adds a pair, or replaces the one with the same typo. False when the pair isn't valid.
    @discardableResult
    public mutating func add(_ pair: Pair) -> Bool {
        guard let clean = Self.cleaned(pair) else { return false }
        if lookup[clean.typo] != nil {
            pairs.removeAll { $0.typo == clean.typo }
        }
        pairs.append(clean)
        lookup[clean.typo] = clean
        return true
    }

    /// Changes the pair for `typo`, which may also rename the typo. False, with nothing changed, when invalid.
    @discardableResult
    public mutating func replace(typo old: String, with pair: Pair) -> Bool {
        guard let clean = Self.cleaned(pair) else { return false }
        guard let index = pairs.firstIndex(where: { $0.typo == old }) else { return add(pair) }
        pairs.removeAll { $0.typo == clean.typo && $0.typo != old }
        let at = pairs.firstIndex(where: { $0.typo == old }) ?? min(index, pairs.count)
        lookup[old] = nil
        pairs[at] = clean
        lookup[clean.typo] = clean
        return true
    }

    public mutating func remove(typo: String) {
        pairs.removeAll { $0.typo == typo }
        lookup[typo] = nil
    }

    public mutating func removeAll() {
        pairs = []
        lookup = [:]
    }

    // MARK: Lookup

    /// The pair for a typed word, ignoring capitals.
    public func pair(for typed: String) -> Pair? { lookup[typed.lowercased()] }

    // MARK: File format

    private struct Envelope: Codable {
        var version: Int
        var pairs: [Pair]
    }

    /// The text of a file the person can keep or import again.
    public func exported() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(version: Self.currentVersion, pairs: pairs))
    }

    /// Reads a list from `{"version":1,"pairs":[{"typo":"…","intended":"…"}]}`. Invalid entries are skipped
    /// and counted. Nothing is merged: the caller decides whether to add or replace.
    public static func parse(_ data: Data) throws -> ImportResult {
        guard data.count <= maxBytes else { throw Problem.tooLarge }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = object["pairs"] as? [Any] else { throw Problem.notAList }
        guard list.count <= maxPairs else { throw Problem.tooMany }
        var result = PersonalCorrections()
        var skipped = 0
        for item in list {
            guard let entry = item as? [String: Any], let typo = entry["typo"] as? String,
                  let intended = entry["intended"] as? String,
                  result.add(Pair(typo: typo, intended: intended,
                                  overridesDictionary: entry["overridesDictionary"] as? Bool ?? false)) else {
                skipped += 1
                continue
            }
        }
        return ImportResult(corrections: result, skipped: skipped)
    }

    /// Adds every pair of `other`, replacing pairs with the same typo. Stops at the size limit.
    public mutating func merge(_ other: PersonalCorrections) {
        for pair in other.pairs where count < Self.maxPairs || lookup[pair.typo] != nil { add(pair) }
    }

    // MARK: Codable

    public init(from decoder: Decoder) throws {
        let envelope = try Envelope(from: decoder)
        self.init(pairs: envelope.pairs)
    }

    public func encode(to encoder: Encoder) throws {
        try Envelope(version: Self.currentVersion, pairs: pairs).encode(to: encoder)
    }
}

/// Keeps the list in one small file in the shared container, so the app writes it and the keyboard reads it.
/// The file never holds typed text, only the pairs the person chose.
public struct PersonalCorrectionsStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// Nil when the app group isn't available to this build.
    public static func shared() -> PersonalCorrectionsStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            .map { PersonalCorrectionsStore(fileURL: $0.appendingPathComponent("personal-corrections.json")) }
    }

    /// Empty when nothing is saved or the file can't be read.
    public func load() -> PersonalCorrections { read().value ?? PersonalCorrections() }

    /// Says whether the file is missing, fine, damaged, or only unreadable for now.
    public func read() -> ListFile<PersonalCorrections> {
        ListFileReading.read(fileURL, maxBytes: PersonalCorrections.maxBytes) {
            (try? PersonalCorrections.parse($0))?.corrections
        }
    }

    /// Keeps a copy of a damaged file. Returns the copy's name, or nil when it could not be copied.
    public func keepCopyOfDamagedFile() -> String? {
        ListFileReading.keepCopy(of: fileURL, called: "personal-corrections")
    }

    public func save(_ corrections: PersonalCorrections) throws {
        if corrections.isEmpty {
            if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
            return
        }
        try ListFileReading.write(corrections.exported(), to: fileURL)
    }
}
