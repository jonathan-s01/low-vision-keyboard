import Foundation

/// Fixes likely typing mistakes in one finished word. It only looks one mistake away, so it
/// stays quick and rarely changes something the person meant.
public struct Autocorrector: Sendable {
    private enum CapitalPattern {
        case allCapitals
        case firstCapital
        case lower
    }

    /// Each word under its lowercased form, kept with the highest logCount for that form.
    private let entries: [String: (word: String, logCount: Double)]
    /// Lowercased words that are never offered as a correction. Typed in full, they are known
    /// words, so they are left alone.
    private let neverSuggest: Set<String>

    private static let alphabet: [Character] = Array("abcdefghijklmnopqrstuvwxyz")

    /// - Parameter words: each word with the natural log of its count. Words are lowercase
    ///   unless they always have capitals, such as "I" and "I'm".
    /// - Parameter neverSuggest: words never offered as a correction, such as swear words.
    public init(words: [(word: String, logCount: Double)], neverSuggest: Set<String> = []) {
        self.neverSuggest = Set(neverSuggest.map { $0.lowercased() })
        var store: [String: (word: String, logCount: Double)] = [:]
        for entry in words {
            let key = entry.word.lowercased()
            if let existing = store[key], existing.logCount >= entry.logCount {
                continue
            }
            store[key] = entry
        }
        entries = store
    }

    /// The word to use instead of `typed`, or nil to leave it alone.
    /// - Parameter neighbors: the letters next to each letter on the keyboard, all lowercase.
    /// - Parameter personal: the person's own pairs, checked first. A pair never overrides a word
    ///   in the dictionary unless the person marked it to.
    public func correction(for typed: String, neighbors: [Character: Set<Character>],
                           personal: PersonalCorrections? = nil) -> String? {
        guard !typed.isEmpty else { return nil }
        let typedChars = Array(typed)
        for ch in typedChars {
            guard ch == "'" || Self.isLetter(ch) else { return nil }
        }

        guard let pattern = Self.capitalPattern(of: typedChars) else { return nil }

        let key = typed.lowercased()
        if let pair = personal?.pair(for: key), entries[key] == nil || pair.overridesDictionary {
            let corrected = Self.applying(pattern, to: pair.intended)
            return corrected == typed ? nil : corrected
        }
        if let entry = entries[key] {
            let corrected = Self.applying(pattern, to: entry.word)
            let hasCapital = entry.word.contains { Self.isLetter($0) && $0.isUppercase }
            return corrected != typed && hasCapital ? corrected : nil
        }

        let keyChars = Array(key)
        let keyLetterCount = keyChars.filter(Self.isLetter).count
        if keyLetterCount == 1 { return nil }

        // Build every word one edit away from the key, keeping the cheapest way to reach each.
        var costs: [String: Double] = [:]
        func consider(_ candidate: String, _ cost: Double) {
            if let existing = costs[candidate] {
                costs[candidate] = min(existing, cost)
            } else {
                costs[candidate] = cost
            }
        }

        let onlyApostrophe = keyLetterCount == 2
        let noAddRemove = onlyApostrophe || keyLetterCount == 3

        // Insert an apostrophe at any position.
        for i in 0...keyChars.count {
            var chars = keyChars
            chars.insert("'", at: i)
            consider(String(chars), 0.5)
        }

        if !onlyApostrophe {
            // Swap two letters that are side by side.
            for i in 0..<(keyChars.count - 1) {
                guard Self.isLetter(keyChars[i]), Self.isLetter(keyChars[i + 1]) else { continue }
                var chars = keyChars
                chars.swapAt(i, i + 1)
                consider(String(chars), 1.5)
            }

            // Replace a letter with one of its neighbors.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                for next in neighbors[ch] ?? [] {
                    var chars = keyChars
                    chars[i] = next
                    consider(String(chars), 2)
                }
            }
        }

        if !noAddRemove {
            // Remove one letter.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                var chars = keyChars
                chars.remove(at: i)
                let doubled = (i > 0 && keyChars[i - 1] == ch)
                    || (i + 1 < keyChars.count && keyChars[i + 1] == ch)
                consider(String(chars), doubled ? 2 : 3)
            }

            // Insert a letter a-z.
            for i in 0...keyChars.count {
                for letter in Self.alphabet {
                    var chars = keyChars
                    chars.insert(letter, at: i)
                    consider(String(chars), 2.5)
                }
            }

            // Replace a letter with any other letter a-z.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                for letter in Self.alphabet where letter != ch {
                    var chars = keyChars
                    chars[i] = letter
                    consider(String(chars), 4.5)
                }
            }
        }

        // Score each known word and pick the highest, breaking ties alphabetically.
        var best: (word: String, key: String, score: Double)?
        for (candidate, cost) in costs {
            guard let entry = entries[candidate], !neverSuggest.contains(candidate) else { continue }
            let score = entry.logCount - 2 * cost
            if let current = best {
                if score > current.score || (score == current.score && candidate < current.key) {
                    best = (entry.word, candidate, score)
                }
            } else {
                best = (entry.word, candidate, score)
            }
        }
        guard let best else { return nil }
        return Self.applying(pattern, to: best.word)
    }

    private static func isLetter(_ ch: Character) -> Bool {
        ("a"..."z").contains(ch) || ("A"..."Z").contains(ch)
    }

    private static func capitalPattern(of chars: [Character]) -> CapitalPattern? {
        let letters = chars.filter(isLetter)
        if letters.count >= 2 && !letters.contains(where: { $0.isLowercase }) {
            return .allCapitals
        }
        let anyUpper = chars.contains { isLetter($0) && $0.isUppercase }
        if let first = chars.first, isLetter(first), first.isUppercase,
           !chars.dropFirst().contains(where: { isLetter($0) && $0.isUppercase }) {
            return .firstCapital
        }
        return anyUpper ? nil : .lower
    }

    private static func applying(_ pattern: CapitalPattern, to word: String) -> String {
        switch pattern {
        case .allCapitals:
            return word.uppercased()
        case .firstCapital:
            return word.prefix(1).uppercased() + String(word.dropFirst())
        case .lower:
            return word
        }
    }
}
