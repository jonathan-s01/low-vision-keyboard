import Foundation

/// A problem with a custom page, in words a person can read. The keyboard never shows these; it
/// repairs the page silently (see `LayoutRules.repair`). The app shows them next to the editor.
public struct LayoutIssue: Hashable, Sendable, Identifiable {
    public let message: String
    public var id: String { message }
    public init(_ message: String) { self.message = message }
}

/// What a custom page has to keep so the keyboard still works.
public enum LayoutRules {
    public static let widthRange: ClosedRange<Double> = 0.5...10
    public static let textLength = 1...4
    /// The most rows and keys in a row a custom page can have. The editor never goes past these, and
    /// a file with more is cut back.
    public static let maxRows = 8
    public static let maxKeysPerRow = 16

    /// The pages a person can customise.
    public static let pages: [KeyboardPage] = [.letters, .numbers, .symbols]

    struct Requirement {
        let name: String
        let matches: @Sendable (KeyAction) -> Bool
        let standard: BuiltInKey
    }

    static func requirements(for page: KeyboardPage) -> [Requirement] {
        var result = [
            Requirement(name: "a delete key", matches: { $0 == .backspace }, standard: .delete),
            // iOS needs a way to the next keyboard whenever it asks for one.
            Requirement(name: "a globe key", matches: { $0 == .nextKeyboard }, standard: .nextKeyboard),
        ]
        switch page {
        case .letters:
            result += [
                Requirement(name: "a 123 key to the numbers page", matches: { $0 == .page(.numbers) },
                            standard: .numbersPage),
                Requirement(name: "a space key", matches: { $0 == .space }, standard: .space),
                Requirement(name: "a return key", matches: { $0 == .returnKey }, standard: .returnKey),
                // The tools and emoji search pages line themselves up with it.
                Requirement(name: "a More key", matches: { $0 == .page(.tools) }, standard: .tools),
            ]
        case .numbers, .symbols:
            result.append(Requirement(name: "an ABC key back to the letters page",
                                      matches: { $0 == .page(.letters) }, standard: .lettersPage))
        default:
            return []
        }
        return result
    }

    /// The row a missing key is added to: delete goes above the bottom row, everything else in it.
    private static func rowForMissing(_ standard: BuiltInKey, rowCount: Int) -> Int {
        standard == .delete && rowCount >= 2 ? rowCount - 2 : rowCount - 1
    }

    public static func standardRows(for page: KeyboardPage) -> [[Key]] {
        switch page {
        case .letters: KeyboardLayout.letters.rows
        case .numbers: KeyboardLayout.numbers.rows
        case .symbols: KeyboardLayout.symbols.rows
        default: []
        }
    }

    // MARK: Checking

    public static func issues(for rows: [[Key]], page: KeyboardPage) -> [LayoutIssue] {
        guard pages.contains(page) else { return [] }
        var result: [LayoutIssue] = []
        if rows.isEmpty {
            return [LayoutIssue("This page has no rows. The standard rows will be used.")]
        }
        var seen: Set<String> = []
        for (row, keys) in rows.enumerated() {
            if keys.isEmpty { result.append(LayoutIssue("Row \(row + 1) has no keys. It will be removed.")) }
            for (column, key) in keys.enumerated() {
                let name = "\(key.spokenName), row \(row + 1), position \(column + 1)"
                if !seen.insert(key.id).inserted {
                    result.append(LayoutIssue("Key \(name) shares its id with another key. It will get a new one."))
                }
                if !(widthRange ~= key.width) {
                    result.append(LayoutIssue("Key \(name) has width \(format(key.width)). Widths go from 0.5 to 10."))
                }
                if case .character(let text) = key.action, !textLength.contains(text.count) || isBlank(text) {
                    result.append(LayoutIssue("Key \(name) needs one to four characters of text."))
                }
            }
        }
        let actions = rows.flatMap { $0.map(\.action) }
        for requirement in requirements(for: page) where !actions.contains(where: requirement.matches) {
            result.append(LayoutIssue("This page needs \(requirement.name). One will be added to row "
                                      + "\(rowForMissing(requirement.standard, rowCount: rows.count) + 1)."))
        }
        return result
    }

    public static func isValid(_ rows: [[Key]], page: KeyboardPage) -> Bool {
        issues(for: rows, page: page).isEmpty
    }

    // MARK: Repairing

    /// Returns a page that passes every rule, changing as little as it can. Never crashes and never
    /// returns an empty page. A page that can't be customised comes back unchanged.
    public static func repair(_ rows: [[Key]], page: KeyboardPage) -> [[Key]] {
        guard pages.contains(page) else { return rows }
        var fixed: [[Key]] = rows.prefix(maxRows).compactMap { row in
            let keys = row.prefix(maxKeysPerRow).compactMap(sanitised)
            return keys.isEmpty ? nil : keys
        }
        if fixed.isEmpty { return standardRows(for: page) }

        var used: Set<String> = []
        for row in fixed.indices {
            for column in fixed[row].indices {
                let key = fixed[row][column]
                if used.insert(key.id).inserted { continue }
                let id = makeID(preferring: nil, avoiding: used)
                used.insert(id)
                fixed[row][column] = Key(id: id, label: key.label, spokenName: key.spokenName, action: key.action,
                                         category: key.category, width: key.width)
            }
        }
        for requirement in requirements(for: page)
        where !fixed.contains(where: { $0.contains { requirement.matches($0.action) } }) {
            var key = requirement.standard.key
            if used.contains(key.id) {
                key = Key(id: makeID(preferring: nil, avoiding: used), label: key.label, spokenName: key.spokenName,
                          action: key.action, category: key.category, width: key.width)
            }
            used.insert(key.id)
            // A full row gives up its last key so the page still has what it needs.
            let target = rowForMissing(requirement.standard, rowCount: fixed.count)
            if fixed[target].count >= maxKeysPerRow { fixed[target].removeLast() }
            fixed[target].append(key)
        }
        return fixed
    }

    private static func sanitised(_ key: Key) -> Key? {
        var label = key.label
        var spoken = key.spokenName
        var action = key.action
        var category = key.category
        if case .character(let text) = key.action {
            let text = String(text.prefix(textLength.upperBound))
            guard !isBlank(text) else { return nil }
            action = .character(text)
            if label.isEmpty { label = text }
            if spoken.isEmpty { spoken = CharacterNames.spokenName(for: text) }
            if category == .action || category == .space { category = autoCategory(for: text) }
        } else if label.isEmpty {
            label = spoken.isEmpty ? "?" : spoken
        }
        if spoken.isEmpty { spoken = label }
        let width = key.width.isFinite ? min(max(key.width, widthRange.lowerBound), widthRange.upperBound) : 1
        return Key(id: key.id.isEmpty ? makeID(preferring: nil, avoiding: []) : key.id, label: label,
                   spokenName: spoken, action: action, category: category, width: width)
    }

    // MARK: Making keys

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy { $0.isWhitespace || $0.isNewline }
    }

    private static func format(_ width: Double) -> String {
        width == width.rounded() ? String(Int(width)) : String(format: "%.2f", width)
    }

    /// vowel, consonant, number or punctuation, from the text.
    public static func autoCategory(for text: String) -> KeyCategory {
        if text.allSatisfy(\.isNumber) { return .number }
        guard let first = text.first, first.isLetter else { return .punctuation }
        return text.count == 1 && "aeiou".contains(first.lowercased()) ? .vowel : .consonant
    }

    /// Nil when the text isn't one to four characters of something visible.
    public static func characterKey(id: String, text: String, spokenName: String? = nil,
                                    width: Double = 1) -> Key? {
        guard textLength.contains(text.count), !isBlank(text) else { return nil }
        let spoken = spokenName.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
            ?? CharacterNames.spokenName(for: text)
        return Key(id: id, label: text, spokenName: spoken, action: .character(text),
                   category: autoCategory(for: text), width: min(max(width, widthRange.lowerBound), widthRange.upperBound))
    }

    /// The text itself for a one character key when that is free, else `custom.` and eight letters or
    /// digits. Once a key has an id it keeps it, so themes keep matching.
    public static func makeID(preferring text: String?, avoiding used: Set<String>,
                              uuid: () -> UUID = UUID.init) -> String {
        if let text, text.count == 1, !used.contains(text) { return text }
        while true {
            let id = "custom." + uuid().uuidString.prefix(8).lowercased()
            if !used.contains(id) { return id }
        }
    }
}

/// The custom pages: what the Custom letter layout uses. Starts as copies of the standard pages.
public struct CustomLayouts: Codable, Hashable, Sendable {
    public var letters: [[Key]]
    public var numbers: [[Key]]
    public var symbols: [[Key]]

    public init() {
        letters = KeyboardLayout.letters.rows
        numbers = KeyboardLayout.numbers.rows
        symbols = KeyboardLayout.symbols.rows
    }

    private enum CodingKeys: String, CodingKey { case letters, numbers, symbols }

    /// Anything missing or broken in a saved file is repaired, so a bad file never breaks the keyboard.
    public init(from decoder: Decoder) throws {
        self.init()
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else { return }
        if let value = try? container.decodeIfPresent([[Key]].self, forKey: .letters) { letters = value }
        if let value = try? container.decodeIfPresent([[Key]].self, forKey: .numbers) { numbers = value }
        if let value = try? container.decodeIfPresent([[Key]].self, forKey: .symbols) { symbols = value }
        self = repaired()
    }

    /// Letters, numbers or symbols. Other pages have no custom version and read as empty.
    public subscript(page: KeyboardPage) -> [[Key]] {
        get {
            switch page {
            case .letters: letters
            case .numbers: numbers
            case .symbols: symbols
            default: []
            }
        }
        set {
            switch page {
            case .letters: letters = newValue
            case .numbers: numbers = newValue
            case .symbols: symbols = newValue
            default: break
            }
        }
    }

    public func repaired() -> CustomLayouts {
        var copy = self
        for page in LayoutRules.pages { copy[page] = LayoutRules.repair(self[page], page: page) }
        return copy
    }

    public func issues(for page: KeyboardPage) -> [LayoutIssue] {
        LayoutRules.issues(for: self[page], page: page)
    }

    /// The page as the keyboard draws it: always valid.
    public func layout(for page: KeyboardPage) -> KeyboardLayout? {
        guard LayoutRules.pages.contains(page) else { return nil }
        return KeyboardLayout(page: page, rows: LayoutRules.repair(self[page], page: page))
    }

    public mutating func reset(_ page: KeyboardPage) {
        self[page] = LayoutRules.standardRows(for: page)
    }
}

/// Edits to one page's rows. Positions are row then index within the row, counting from 0.
/// These never crash on a bad position; they do nothing.
public enum LayoutEditing {
    private static func ids(_ rows: [[Key]], page: KeyboardPage) -> Set<String> {
        var used = Set(rows.flatMap { $0.map(\.id) })
        // The optional number row sits above the letters and uses these ids.
        if page == .letters { used.formUnion(KeyboardLayout.numbers.rows[0].map(\.id)) }
        return used
    }

    /// Adds a key at `index` in `row` (the end when nil). Returns the new key, or nil when the text is not
    /// one to four visible characters or the position doesn't exist.
    @discardableResult
    public static func addKey(_ kind: NewKeyKind, to rows: inout [[Key]], page: KeyboardPage, row: Int,
                              at index: Int? = nil, uuid: () -> UUID = UUID.init) -> Key? {
        guard rows.indices.contains(row), rows[row].count < LayoutRules.maxKeysPerRow else { return nil }
        let used = ids(rows, page: page)
        let key: Key
        switch kind {
        case .character(let text, let spoken):
            guard let made = LayoutRules.characterKey(
                id: LayoutRules.makeID(preferring: text, avoiding: used, uuid: uuid), text: text,
                spokenName: spoken) else { return nil }
            key = made
        case .builtIn(let builtIn):
            let standard = builtIn.key
            key = used.contains(standard.id) ? copy(of: standard, avoiding: used, uuid: uuid) : standard
        case .copy(let original):
            key = copy(of: original, avoiding: used, uuid: uuid)
        }
        rows[row].insert(key, at: min(max(index ?? rows[row].count, 0), rows[row].count))
        return key
    }

    private static func copy(of key: Key, avoiding used: Set<String>, uuid: () -> UUID) -> Key {
        Key(id: LayoutRules.makeID(preferring: nil, avoiding: used, uuid: uuid), label: key.label,
            spokenName: key.spokenName, action: key.action, category: key.category, width: key.width)
    }

    public static func replaceKey(in rows: inout [[Key]], row: Int, index: Int, with key: Key) {
        guard rows.indices.contains(row), rows[row].indices.contains(index) else { return }
        rows[row][index] = key
    }

    public static func removeKey(from rows: inout [[Key]], row: Int, index: Int) {
        guard rows.indices.contains(row), rows[row].indices.contains(index) else { return }
        rows[row].remove(at: index)
    }

    /// Moves a key to `toIndex` (its final index) in `toRow`. The destination index is clamped.
    public static func moveKey(in rows: inout [[Key]], fromRow: Int, fromIndex: Int, toRow: Int, toIndex: Int) {
        guard rows.indices.contains(fromRow), rows[fromRow].indices.contains(fromIndex),
              rows.indices.contains(toRow),
              fromRow == toRow || rows[toRow].count < LayoutRules.maxKeysPerRow else { return }
        let key = rows[fromRow].remove(at: fromIndex)
        rows[toRow].insert(key, at: min(max(toIndex, 0), rows[toRow].count))
    }

    /// For List's onMove inside one row.
    public static func moveKeys(in rows: inout [[Key]], row: Int, fromOffsets: IndexSet, toOffset: Int) {
        guard rows.indices.contains(row) else { return }
        let moving = fromOffsets.filter { rows[row].indices.contains($0) }.sorted()
        guard !moving.isEmpty else { return }
        let items = moving.map { rows[row][$0] }
        let before = moving.filter { $0 < toOffset }.count
        for index in moving.reversed() { rows[row].remove(at: index) }
        rows[row].insert(contentsOf: items, at: min(max(toOffset - before, 0), rows[row].count))
    }

    public static func addRow(to rows: inout [[Key]], at index: Int? = nil) {
        guard rows.count < LayoutRules.maxRows else { return }
        rows.insert([], at: min(max(index ?? rows.count, 0), rows.count))
    }

    /// Removes the row and its keys.
    public static func removeRow(from rows: inout [[Key]], at index: Int) {
        guard rows.indices.contains(index) else { return }
        rows.remove(at: index)
    }

    /// Moves a row so it ends up at `to`.
    public static func moveRow(in rows: inout [[Key]], from: Int, to: Int) {
        guard rows.indices.contains(from), rows.indices.contains(to) else { return }
        rows.insert(rows.remove(at: from), at: to)
    }

    public static func moveRows(in rows: inout [[Key]], fromOffsets: IndexSet, toOffset: Int) {
        let moving = fromOffsets.filter { rows.indices.contains($0) }.sorted()
        guard !moving.isEmpty else { return }
        let items = moving.map { rows[$0] }
        let before = moving.filter { $0 < toOffset }.count
        for index in moving.reversed() { rows.remove(at: index) }
        rows.insert(contentsOf: items, at: min(max(toOffset - before, 0), rows.count))
    }
}
