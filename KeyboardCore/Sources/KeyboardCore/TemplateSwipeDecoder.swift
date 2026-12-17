import CoreGraphics
import Foundation

/// Matches a swipe against a template path for each word (the SHARK2 idea).
/// Distances are in key widths, vertical ones in row heights, so screen size doesn't matter.
public final class TemplateSwipeDecoder: SwipeDecoding, @unchecked Sendable {
    /// Values to tune. The defaults were tuned on synthetic swipes.
    public struct Tuning: Sendable {
        public var sampleCount = 48
        /// Gaussian widths. The shape one is in bounding-box sides, the others in key widths.
        /// An infinite width switches that part off.
        public var shapeSigma = 0.1
        public var locationSigma = 1.0
        /// Distance from the swipe's start and end to the word's first and last key.
        public var endpointSigma = 0.8
        /// How close the swipe comes to each letter, in order.
        public var passSigma = 0.8
        /// A letter further than this from the swipe costs no more than this.
        public var passCap = 1.2
        /// Distance from the swipe back to the word's own path, which punishes left-out corners.
        public var pathFitSigma = 1.0
        /// How much log word frequency counts against the path match.
        public var frequencyWeight = 0.2
        /// How much the previous word counts. 0 switches it off. See `bigramMix`.
        public var bigramWeight = 0.35
        /// Share of a word's probability that comes from the previous word, the rest being how
        /// common the word is anyway. The bonus is `bigramWeight * ln(1 - mix + mix * P(word | previous) / P(word))`.
        public var bigramMix = 0.5
        /// Extra weight of samples at the swipe's own corners.
        public var cornerWeight = 2.0
        /// How many nearest keys the first and last letters may be.
        public var endKeys = 4
        /// First and last keys further than this from the swipe's ends are skipped.
        public var endReach = 2.2
        public init() {}
    }

    public let tuning: Tuning
    /// Which words follow which, if loaded. Used when `candidates` gets a previous word.
    public let bigrams: BigramModel?
    /// ln of each word's share of all counts.
    private let logShares: [Float]
    public var wordCount: Int { words.count }

    public let words: [String]
    /// Natural log of each word's count, in the same order as `words`.
    public let logCounts: [Float]
    /// Letters 0...25 of every word with doubles collapsed and apostrophes dropped, one after another.
    private let letters: [UInt8]
    private let offsets: [UInt32]
    /// Word indexes by first letter * 26 + last letter.
    private let buckets: [[UInt32]]
    /// Words that are never offered, such as swear words. They are still known words, so
    /// autocorrect leaves them alone when typed letter by letter. Lowercase.
    public let neverSuggest: Set<String>
    /// True for each word in `words` that is in `neverSuggest`.
    private let blocked: [Bool]

    /// - Parameter words: Most frequent first. The weight is the natural log of the count.
    /// - Parameter neverSuggest: words never returned as candidates, matched without regard to case.
    public init(words entries: [(word: String, logCount: Double)], tuning: Tuning = Tuning(),
                neverSuggest: Set<String> = [],
                bigrams makeBigrams: (([String]) -> BigramModel?)? = nil) {
        self.tuning = tuning
        let lowered = Set(neverSuggest.map { $0.lowercased() })
        self.neverSuggest = lowered
        var words: [String] = []
        var logCounts: [Float] = []
        var letters: [UInt8] = []
        var offsets: [UInt32] = [0]
        var buckets = [[UInt32]](repeating: [], count: 26 * 26)
        for entry in entries {
            var template: [UInt8] = []
            for byte in entry.word.utf8 {
                guard byte != UInt8(ascii: "'") else { continue }
                let lower = byte | 0x20
                guard lower >= UInt8(ascii: "a"), lower <= UInt8(ascii: "z") else { template = []; break }
                let index = lower - UInt8(ascii: "a")
                if template.last != index { template.append(index) }
            }
            guard !template.isEmpty else { continue }
            buckets[Int(template[0]) * 26 + Int(template[template.count - 1])].append(UInt32(words.count))
            words.append(entry.word)
            logCounts.append(Float(entry.logCount))
            letters.append(contentsOf: template)
            offsets.append(UInt32(letters.count))
        }
        self.words = words
        self.logCounts = logCounts
        self.letters = letters
        self.offsets = offsets
        self.buckets = buckets
        self.blocked = words.map { lowered.contains($0.lowercased()) }
        let top = logCounts.max() ?? 0
        let total = logCounts.reduce(0.0) { $0 + exp(Double($1 - top)) }
        let offset = Float(top) + Float(log(max(total, 1e-300)))
        self.logShares = logCounts.map { $0 - offset }
        self.bigrams = tuning.bigramWeight > 0 ? makeBigrams?(words) : nil
    }

    /// For tests. Frequencies follow the order, like Zipf's law.
    public convenience init(words: [String], tuning: Tuning = Tuning()) {
        self.init(words: words.enumerated().map { ($0.element, 20 - log(Double($0.offset + 1))) },
                  tuning: tuning)
    }

    /// Reads the word list that ships with the package.
    /// The bigrams load too, unless `tuning.bigramWeight` is 0.
    public static func bundled(tuning: Tuning = Tuning()) throws -> TemplateSwipeDecoder {
        guard let url = Bundle.module.url(forResource: "words", withExtension: "txt") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        var entries: [(word: String, logCount: Double)] = []
        entries.reserveCapacity(52_000)
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            var start = 0
            var tab = -1
            for i in 0..<raw.count where raw[i] == 10 || raw[i] == 9 {
                if raw[i] == 9 { tab = i; continue }
                if tab > start,
                   let word = String(bytes: raw[start..<tab], encoding: .utf8),
                   let weight = Double(String(decoding: raw[(tab + 1)..<i], as: UTF8.self)) {
                    entries.append((word, weight / 10))
                }
                start = i + 1
                tab = -1
            }
        }
        return TemplateSwipeDecoder(words: entries, tuning: tuning, neverSuggest: bundledNeverSuggest(),
                                    bigrams: { BigramModel.bundled(words: $0) })
    }

    /// The bundled `blocked.txt` (built by `scripts/make_blocklist.py`), one lowercase word a line.
    /// Empty if the file is missing, so a packaging mistake never stops typing.
    public static func bundledNeverSuggest() -> Set<String> {
        guard let url = Bundle.module.url(forResource: "blocked", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return Set(text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty })
    }

    /// Bytes held by the index, for measuring. Strings are counted at their inline size.
    public var approximateMemoryBytes: Int {
        words.count * MemoryLayout<String>.stride
            + words.reduce(0) { $0 + ($1.utf8.count > 15 ? $1.utf8.count + 32 : 0) }
            + logCounts.count * 8 + letters.count + offsets.count * 4
            + buckets.reduce(0) { $0 + $1.count * 4 + 24 } + (bigrams?.approximateMemoryBytes ?? 0)
    }

    // MARK: Decoding

    public func candidates(for path: [CGPoint], letterCenters: [Character: CGPoint], keyWidth: Double,
                           limit: Int) -> [SwipeCandidate] {
        candidates(for: path, letterCenters: letterCenters, keyWidth: keyWidth, limit: limit, previousWord: nil)
    }

    @_optimize(speed)
    public func candidates(for path: [CGPoint], letterCenters: [Character: CGPoint], keyWidth: Double,
                           limit: Int, previousWord: String?) -> [SwipeCandidate] {
        guard path.count >= 2, keyWidth > 0, limit > 0, !words.isEmpty else { return [] }
        let space = KeySpace(centers: letterCenters, keyWidth: keyWidth)
        guard space.count >= 2 else { return [] }
        let points = path.map { space.normalise($0) }
        let pathLength = Self.length(of: points)
        guard pathLength >= 0.3 else { return [] }

        let t = tuning
        let count = t.sampleCount
        let sampled = Self.resample(points, count: count)
        let shape = Self.normalisedShape(sampled)
        let start = points[0], end = points[points.count - 1]
        let first = space.nearest(to: start, count: t.endKeys)
        let last = space.nearest(to: end, count: t.endKeys)

        // Weight of each sample: the swipe's own corners count more.
        var weights = [Double](repeating: 1, count: count)
        if t.cornerWeight > 0 {
            let reach = max(count / 12, 2)
            for i in reach..<(count - reach) {
                let a = sampled[i] - sampled[i - reach], b = sampled[i + reach] - sampled[i]
                let la = (a.x * a.x + a.y * a.y).squareRoot(), lb = (b.x * b.x + b.y * b.y).squareRoot()
                guard la > 1e-6, lb > 1e-6 else { continue }
                let turn = 1 - (a.x * b.x + a.y * b.y) / (la * lb)  // 0 straight, 2 reversed
                weights[i] += t.cornerWeight * turn
            }
        }
        let weightTotal = weights.reduce(0, +)

        let shapeScale = 1 / (2 * t.shapeSigma * t.shapeSigma)
        let locationScale = 1 / (2 * t.locationSigma * t.locationSigma)
        let endpointScale = 1 / (2 * t.endpointSigma * t.endpointSigma)
        let passScale = 1 / (2 * t.passSigma * t.passSigma)
        let fitScale = 1 / (2 * t.pathFitSigma * t.pathFitSigma)
        let reachSquared = t.endReach * t.endReach
        let capSquared = t.passCap * t.passCap
        let context = t.bigramWeight > 0 ? bigrams?.context(previousWord: previousWord) : nil
        let unseenBonus = t.bigramWeight * log(max(1 - t.bigramMix, 1e-9))

        var best: [(score: Double, index: Int)] = []
        var template = [SIMD2<Double>]()
        var resampled = [SIMD2<Double>](repeating: .zero, count: count)
        var previous = [Double](repeating: 0, count: count)
        var current = [Double](repeating: 0, count: count)
        for f in first {
            for l in last {
                for word in buckets[f * 26 + l] {
                    let index = Int(word)
                    if blocked[index] { continue }
                    let range = Int(offsets[index])..<Int(offsets[index + 1])
                    template.removeAll(keepingCapacity: true)
                    var missing = false
                    for letter in letters[range] {
                        guard let centre = space.centres[Int(letter)] else { missing = true; break }
                        template.append(centre)
                    }
                    if missing { continue }
                    let d0 = template[0] - start, d1 = template[template.count - 1] - end
                    let startSquared = d0.x * d0.x + d0.y * d0.y, endSquared = d1.x * d1.x + d1.y * d1.y
                    if startSquared > reachSquared || endSquared > reachSquared { continue }
                    let templateLength = Self.length(of: template)
                    // Cutting corners shortens a swipe, wobble lengthens it.
                    if pathLength < templateLength * 0.55 - 1 || pathLength > templateLength * 1.9 + 2 { continue }

                    var score = -(startSquared + endSquared) * endpointScale
                    if template.count == 1 { template.append(template[0]) }
                    Self.resample(template, count: count, into: &resampled)
                    var location = 0.0
                    for i in 0..<count {
                        let d = resampled[i] - sampled[i]
                        location += weights[i] * (d.x * d.x + d.y * d.y)
                    }
                    location /= weightTotal
                    score -= location * locationScale
                    if templateLength > 0.01, let shape {
                        let (cx, cy, side) = Self.centroidAndSide(resampled)
                        var sum = 0.0
                        for i in 0..<count {
                            let dx = (resampled[i].x - cx) / side - shape[i].x
                            let dy = (resampled[i].y - cy) / side - shape[i].y
                            sum += weights[i] * (dx * dx + dy * dy)
                        }
                        score -= sum / weightTotal * shapeScale
                    }
                    if passScale > 0 {
                        // Each letter in order takes the closest sample at or after the previous one's.
                        for (n, letter) in letters[range].enumerated() {
                            let centre = space.centres[Int(letter)]!
                            var running = Double.infinity
                            for j in 0..<count {
                                if n > 0 { running = min(running, previous[j]) } else { running = 0 }
                                let d = sampled[j] - centre
                                current[j] = running + min(d.x * d.x + d.y * d.y, capSquared)
                            }
                            swap(&previous, &current)
                        }
                        score -= (previous.min() ?? 0) * passScale
                    }
                    if fitScale > 0 {
                        var sum = 0.0
                        for i in 0..<count { sum += weights[i] * Self.squaredDistance(from: sampled[i], toPolyline: template) }
                        score -= sum / weightTotal * fitScale
                    }
                    score += t.frequencyWeight * Double(logCounts[index])
                    if let context {
                        if let cost = context.cost(of: index) {
                            let ratio = exp(-cost - Double(logShares[index]))
                            score += t.bigramWeight * log(1 - t.bigramMix + t.bigramMix * ratio)
                        } else {
                            score += unseenBonus
                        }
                    }
                    best.append((score, index))
                }
            }
        }
        best.sort { $0.score > $1.score }
        return best.prefix(limit).map { SwipeCandidate(word: words[$0.index], score: $0.score) }
    }

    @_optimize(speed)
    private static func squaredDistance(from p: SIMD2<Double>, toPolyline line: [SIMD2<Double>]) -> Double {
        var best = Double.infinity
        for i in 1..<line.count {
            let a = line[i - 1], ab = line[i] - a, ap = p - a
            let length = ab.x * ab.x + ab.y * ab.y
            let t = length > 1e-12 ? min(max((ap.x * ab.x + ap.y * ab.y) / length, 0), 1) : 0
            let d = ap - ab * t
            best = min(best, d.x * d.x + d.y * d.y)
        }
        return best
    }

    // MARK: Geometry

    /// Letter centres in key units: x in key widths, y in row heights.
    private struct KeySpace {
        var centres = [SIMD2<Double>?](repeating: nil, count: 26)
        let keyWidth: Double
        let rowHeight: Double
        var count = 0

        @_optimize(speed)
        init(centers: [Character: CGPoint], keyWidth: Double) {
            self.keyWidth = keyWidth
            var ys = Set<Double>()
            for (character, point) in centers {
                guard let ascii = character.lowercased().first?.asciiValue,
                      ascii >= UInt8(ascii: "a"), ascii <= UInt8(ascii: "z") else { continue }
                ys.insert(point.y.rounded())
            }
            // The gap between rows. Keys can be much taller than wide.
            let sorted = ys.sorted()
            let gaps = zip(sorted, sorted.dropFirst()).map { $1 - $0 }.filter { $0 > keyWidth * 0.3 }
            rowHeight = gaps.min() ?? keyWidth
            for (character, point) in centers {
                guard let ascii = character.lowercased().first?.asciiValue,
                      ascii >= UInt8(ascii: "a"), ascii <= UInt8(ascii: "z") else { continue }
                centres[Int(ascii - UInt8(ascii: "a"))] = normalise(point)
            }
            count = centres.compactMap { $0 }.count
        }

        @_optimize(speed)
        func normalise(_ point: CGPoint) -> SIMD2<Double> {
            SIMD2(point.x / keyWidth, point.y / rowHeight)
        }

        @_optimize(speed)
        func nearest(to point: SIMD2<Double>, count: Int) -> [Int] {
            var found: [(distance: Double, letter: Int)] = []
            for (letter, centre) in centres.enumerated() {
                guard let centre else { continue }
                let d = centre - point
                found.append((d.x * d.x + d.y * d.y, letter))
            }
            found.sort { $0.distance < $1.distance }
            return found.prefix(count).map(\.letter)
        }
    }

    @_optimize(speed)
    private static func length(of points: [SIMD2<Double>]) -> Double {
        var total = 0.0
        for i in 1..<max(points.count, 1) {
            let d = points[i] - points[i - 1]
            total += (d.x * d.x + d.y * d.y).squareRoot()
        }
        return total
    }

    @_optimize(speed)
    private static func resample(_ points: [SIMD2<Double>], count: Int) -> [SIMD2<Double>] {
        var output = [SIMD2<Double>](repeating: .zero, count: count)
        resample(points, count: count, into: &output)
        return output
    }

    /// Equally spaced points along the path, including both ends.
    @_optimize(speed)
    private static func resample(_ points: [SIMD2<Double>], count: Int, into output: inout [SIMD2<Double>]) {
        let total = length(of: points)
        guard total > 1e-9 else {
            for i in 0..<count { output[i] = points[0] }
            return
        }
        let step = total / Double(count - 1)
        var segment = 1
        var segmentStart = 0.0
        output[0] = points[0]
        for i in 1..<count {
            let target = step * Double(i)
            while segment < points.count - 1 {
                let d = points[segment] - points[segment - 1]
                let segmentLength = (d.x * d.x + d.y * d.y).squareRoot()
                if segmentStart + segmentLength >= target { break }
                segmentStart += segmentLength
                segment += 1
            }
            let a = points[segment - 1], b = points[segment]
            let d = b - a
            let segmentLength = (d.x * d.x + d.y * d.y).squareRoot()
            let t = segmentLength > 1e-12 ? min(max((target - segmentStart) / segmentLength, 0), 1) : 0
            output[i] = a + d * t
        }
    }

    @_optimize(speed)
    private static func centroidAndSide(_ points: [SIMD2<Double>]) -> (Double, Double, Double) {
        var sum = SIMD2<Double>.zero
        var low = points[0], high = points[0]
        for p in points {
            sum += p
            low = pointwiseMin(low, p)
            high = pointwiseMax(high, p)
        }
        let n = Double(points.count)
        return (sum.x / n, sum.y / n, max(high.x - low.x, high.y - low.y, 1e-9))
    }

    /// Centred on the centroid and divided by the longer bounding-box side. Nil if the path is a dot.
    @_optimize(speed)
    private static func normalisedShape(_ points: [SIMD2<Double>]) -> [SIMD2<Double>]? {
        let (cx, cy, side) = centroidAndSide(points)
        guard side > 0.05 else { return nil }
        return points.map { SIMD2(($0.x - cx) / side, ($0.y - cy) / side) }
    }
}
