import Foundation

/// Word suggestions for the preview strip: completions of the word being typed, and likely next words.
///
/// It is a sorted copy of the word list, so a lookup is a binary search plus a scan of the words that
/// share the typed letters, with no work on the main thread beyond that (well under a millisecond).
/// The person's own words come in through the word list, and words in `neverSuggest` are never offered.
/// Nothing typed is stored: a lookup only reads.
public final class WordSuggester: @unchecked Sendable {
    public let words: [String]
    private let logCounts: [Float]
    /// Lowercase words, sorted.
    private let keys: [String]
    /// Position in `words` of each of `keys`.
    private let order: [Int32]
    private let blocked: [Bool]
    private let bigrams: BigramModel?
    /// ln of the total count, so a count becomes a share like the swipe decoder's.
    private let logTotal: Float
    private let bigramWeight: Double
    private let bigramMix: Double

    /// - Parameter words: most frequent first; the weight is the natural log of the count.
    /// - Parameter neverSuggest: lowercase words that are never offered.
    /// - Parameter bigrams: word-pair data built for exactly this list, or nil.
    public init(words entries: [(word: String, logCount: Double)], neverSuggest: Set<String> = [],
                bigrams: BigramModel? = nil, bigramWeight: Double = 1.01, bigramMix: Double = 0.5) {
        let list = entries.map(\.word)
        words = list
        logCounts = entries.map { Float($0.logCount) }
        let lowered = list.map { Self.key($0) }
        let sorted = (0..<list.count).sorted { lowered[$0] < lowered[$1] }
        order = sorted.map { Int32($0) }
        keys = sorted.map { lowered[$0] }
        let never = Set(neverSuggest.map { $0.lowercased() })
        blocked = lowered.map { never.contains($0) }
        self.bigrams = bigrams
        self.bigramWeight = bigramWeight
        self.bigramMix = bigramMix
        let top = logCounts.max() ?? 0
        logTotal = top + Float(log(max(logCounts.reduce(0.0) { $0 + exp(Double($1 - top)) }, 1e-300)))
    }

    /// Uses the decoder's word list (which already holds the person's own words), its blocked words and its pairs.
    public convenience init(decoder: TemplateSwipeDecoder) {
        self.init(words: zip(decoder.words, decoder.logCounts).map { (word: $0, logCount: Double($1)) },
                  neverSuggest: decoder.neverSuggest, bigrams: decoder.bigrams,
                  bigramWeight: decoder.tuning.bigramWeight, bigramMix: decoder.tuning.bigramMix)
    }

    /// Bytes held, for measuring. Strings are counted at their inline size.
    public var approximateMemoryBytes: Int {
        // The word list itself is shared with the decoder, so only what this index adds is counted.
        keys.count * MemoryLayout<String>.stride
            + keys.reduce(0) { $0 + ($1.utf8.count > 15 ? $1.utf8.count + 32 : 0) }
            + order.count * 4 + blocked.count + logCounts.count * 4
    }

    private static func key(_ word: String) -> String {
        word.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
    }

    // MARK: Suggestions

    /// Up to `limit` words for the person to tap, best first, already in the case they should be typed in.
    ///
    /// With letters typed: the typed word itself first when it is a known word, so tapping it is safe,
    /// then longer words that start with those letters. With nothing typed: likely next words after
    /// `previousWord`. `capitalizeFirst` and `allCaps` give the case for next words, from the shift key;
    /// completions follow the typed letters as well.
    public func suggestions(partial: String, previousWord: String?, limit: Int,
                            capitalizeFirst: Bool = false, allCaps: Bool = false) -> [String] {
        guard limit > 0 else { return [] }
        let context = previousWord.flatMap { bigrams?.context(previousWord: $0) }
        let lower = Self.key(partial)
        let found: [String]
        if lower.isEmpty {
            guard let context else { return [] }
            let ids = context.mostLikely(limit: limit) { [self] id in id < words.count && !blocked[id] }
            found = ids.map { words[$0] }
        } else {
            found = completions(of: lower, limit: limit, context: context)
        }
        let first = capitalizeFirst || partial.first?.isUppercase == true
        let caps = allCaps || Self.isAllCaps(partial)
        var result: [String] = []
        var seen: Set<String> = []
        for (index, word) in found.enumerated() {
            // The exact word is shown as it was typed, so tapping it changes nothing.
            let shown = index == 0 && !lower.isEmpty && Self.key(word) == lower && word.count == partial.count
                ? partial : Self.cased(word, capitalizeFirst: first, allCaps: caps)
            if seen.insert(shown.lowercased()).inserted { result.append(shown) }
        }
        return result
    }

    /// The typed word if known, then the most likely longer words. All in the list's own spelling.
    private func completions(of lower: String, limit: Int, context: BigramModel.Context?) -> [String] {
        var result: [String] = []
        let start = lowerBound(lower)
        // The exact word first, if it is in the list and not blocked.
        var exact: Int?
        var best: [(score: Float, id: Int)] = []
        let room = limit
        var position = start
        while position < keys.count, keys[position].hasPrefix(lower) {
            let id = Int(order[position])
            position += 1
            guard !blocked[id] else { continue }
            if keys[position - 1] == lower {
                // Prefer the spelling that is a word of its own, such as "I" over "i".
                if exact == nil { exact = id }
                continue
            }
            let score = score(of: id, context: context)
            if best.count == room, score <= best[best.count - 1].score { continue }
            var place = best.count
            while place > 0, best[place - 1].score < score { place -= 1 }
            best.insert((score, id), at: place)
            if best.count > room { best.removeLast() }
        }
        if let exact { result.append(words[exact]) }
        result.append(contentsOf: best.prefix(limit - result.count).map { words[$0.id] })
        return Array(result.prefix(limit))
    }

    /// ln of how likely the word is: how common it is, plus a bonus when it often follows the previous word.
    private func score(of id: Int, context: BigramModel.Context?) -> Float {
        let count = logCounts[id]
        guard let context else { return count }
        guard let cost = context.cost(of: id) else { return count + Float(bigramWeight * log(1 - bigramMix)) }
        let share = Double(count - logTotal)
        let ratio = exp(-cost - share)
        return count + Float(bigramWeight * log(1 - bigramMix + bigramMix * ratio))
    }

    /// The first position whose key is not before `prefix`.
    private func lowerBound(_ prefix: String) -> Int {
        var low = 0, high = keys.count
        while low < high {
            let mid = (low + high) >> 1
            if keys[mid] < prefix { low = mid + 1 } else { high = mid }
        }
        return low
    }

    // MARK: Case

    /// A word in the case it should be typed in. A word with capitals of its own, such as a name or
    /// "iPhone", keeps them unless everything is in capitals.
    public static func cased(_ word: String, capitalizeFirst: Bool, allCaps: Bool) -> String {
        if allCaps { return word.uppercased() }
        guard capitalizeFirst, word == word.lowercased(), let first = word.first else { return word }
        return first.uppercased() + word.dropFirst()
    }

    /// Two or more letters, all capitals.
    public static func isAllCaps(_ text: String) -> Bool {
        let letters = text.filter(\.isLetter)
        return letters.count >= 2 && letters == letters.uppercased()
    }
}
