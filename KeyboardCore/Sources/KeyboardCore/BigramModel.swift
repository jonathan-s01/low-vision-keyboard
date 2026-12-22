import Foundation

/// How likely each word is to follow another, from the bundled `bigrams.bin`
/// (built by `scripts/make_bigrams.py`). Words are identified by their position in `words.txt`.
public final class BigramModel: @unchecked Sendable {
    /// Previous words (positions in the word list), ascending.
    private let previous: [UInt16]
    /// `offsets[i]..<offsets[i + 1]` are the pairs that follow `previous[i]`.
    private let offsets: [UInt32]
    private let next: [UInt16]
    /// -ln(probability) in steps of 1/16.
    private let cost: [UInt8]
    /// Lowercase previous word, without apostrophes, to its position in the word list.
    private let lookup: [String: Int]

    public var pairCount: Int { next.count }
    /// Bytes held, for measuring.
    public var approximateMemoryBytes: Int {
        previous.count * 2 + offsets.count * 4 + next.count * 2 + cost.count
            + lookup.count * (MemoryLayout<String>.stride + 8 + 16)
    }

    /// Nil if the data is damaged or was built for a different word list.
    public init?(data: Data, words: [String]) {
        guard data.count >= 20, data.prefix(4) == Data("BGM1".utf8) else { return nil }
        func word(_ offset: Int) -> Int {
            Int(data[data.startIndex + offset]) | Int(data[data.startIndex + offset + 1]) << 8
                | Int(data[data.startIndex + offset + 2]) << 16 | Int(data[data.startIndex + offset + 3]) << 24
        }
        let wordCount = word(4), sum = word(8), previousCount = word(12), pairCount = word(16)
        guard wordCount == words.count, UInt32(sum) == Self.checksum(words),
              data.count == 20 + previousCount * 2 + (previousCount + 1) * 4 + pairCount * 3 else { return nil }
        var position = 20
        func read16(_ count: Int) -> [UInt16] {
            let result = (0..<count).map { i -> UInt16 in
                UInt16(data[data.startIndex + position + i * 2]) | UInt16(data[data.startIndex + position + i * 2 + 1]) << 8
            }
            position += count * 2
            return result
        }
        previous = read16(previousCount)
        offsets = (0...previousCount).map { i in UInt32(word(position + i * 4)) }
        position += (previousCount + 1) * 4
        next = read16(pairCount)
        cost = Array(data[(data.startIndex + position)..<(data.startIndex + position + pairCount)])
        guard offsets.last == UInt32(pairCount), previous.allSatisfy({ Int($0) < words.count }) else { return nil }
        var lookup: [String: Int] = [:]
        lookup.reserveCapacity(previousCount)
        for id in previous {
            let key = Self.key(words[Int(id)])
            if lookup[key] == nil { lookup[key] = Int(id) }
        }
        self.lookup = lookup
    }

    /// Reads the bigrams that ship with the package. Nil if missing or built for another word list.
    public static func bundled(words: [String]) -> BigramModel? {
        guard let url = Bundle.module.url(forResource: "bigrams", withExtension: "bin"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        return BigramModel(data: data, words: words)
    }

    /// FNV-1a over the words, each followed by a newline. The same sum `make_bigrams.py` writes.
    static func checksum(_ words: [String]) -> UInt32 {
        var h: UInt32 = 0x811C_9DC5
        for word in words {
            for byte in word.utf8 { h = (h ^ UInt32(byte)) &* 0x0100_0193 }
            h = (h ^ 10) &* 0x0100_0193
        }
        return h
    }

    private static func key(_ word: String) -> String {
        word.lowercased().replacingOccurrences(of: "'", with: "")
    }

    /// The word before the one being swiped, as typed. Case doesn't matter. Punctuation at its
    /// end that finishes a sentence (. ! ? or an ellipsis) means the new word starts a sentence,
    /// so there is no context. Other punctuation, like a comma or quote, is ignored.
    public func context(previousWord: String?) -> Context? {
        guard var text = previousWord?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let closers = CharacterSet(charactersIn: ")]}\"'\u{201D}\u{2019}\u{00BB}")
        while let last = text.unicodeScalars.last, closers.contains(last) { text.unicodeScalars.removeLast() }
        guard let last = text.last, !".!?\u{2026}\n".contains(last) else { return nil }
        let opening = CharacterSet(charactersIn: "([{\"'\u{201C}\u{2018}\u{00AB}")
        while let first = text.unicodeScalars.first, opening.contains(first) { text.unicodeScalars.removeFirst() }
        let trailing = CharacterSet(charactersIn: ",;:\u{2014}-")
        while let last = text.unicodeScalars.last, trailing.contains(last) { text.unicodeScalars.removeLast() }
        let normalised = text.replacingOccurrences(of: "\u{2019}", with: "'")
        guard let id = lookup[Self.key(normalised)],
              let slot = Self.search(previous, UInt16(id)) else { return nil }
        return Context(model: self, lower: Int(offsets[slot]), upper: Int(offsets[slot + 1]))
    }

    /// The words that can follow one particular word.
    public struct Context {
        fileprivate let model: BigramModel
        fileprivate let lower: Int
        fileprivate let upper: Int

        /// -ln P(word | previous) if the pair is in the data.
        @inline(__always)
        public func cost(of word: Int) -> Double? {
            guard word < 65536, let at = BigramModel.search(model.next, UInt16(word), lower: lower, upper: upper) else { return nil }
            return Double(model.cost[at]) / 16
        }

        /// The words most likely to follow, as positions in the word list, most likely first.
        /// `allowed` can leave words out. Only reads the pairs of this one word.
        public func mostLikely(limit: Int, allowed: (Int) -> Bool = { _ in true }) -> [Int] {
            guard limit > 0 else { return [] }
            var best: [(word: Int, cost: UInt8)] = []
            for at in lower..<upper {
                let cost = model.cost[at]
                if best.count == limit, cost >= best[best.count - 1].cost { continue }
                let word = Int(model.next[at])
                guard allowed(word) else { continue }
                var place = best.count
                while place > 0, best[place - 1].cost > cost { place -= 1 }
                best.insert((word, cost), at: place)
                if best.count > limit { best.removeLast() }
            }
            return best.map(\.word)
        }
    }

    private static func search(_ array: [UInt16], _ value: UInt16) -> Int? {
        search(array, value, lower: 0, upper: array.count)
    }

    @inline(__always)
    fileprivate static func search(_ array: [UInt16], _ value: UInt16, lower: Int, upper: Int) -> Int? {
        var low = lower, high = upper
        while low < high {
            let mid = (low + high) >> 1
            let v = array[mid]
            if v == value { return mid }
            if v < value { low = mid + 1 } else { high = mid }
        }
        return nil
    }
}
