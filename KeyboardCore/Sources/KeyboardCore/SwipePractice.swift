import CoreGraphics
import Foundation

/// How far a person's swipes land from where they aim: x in key widths (right is positive), y in row
/// heights (down is positive). The keyboard subtracts it from a swipe before decoding.
public struct SwipeOffset: Codable, Hashable, Sendable {
    public static let zero = SwipeOffset(x: 0, y: 0)
    /// The most a correction may move a swipe, per axis.
    public static let limit = 0.4

    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public var isZero: Bool { x == 0 && y == 0 }

    /// Both numbers inside ±`limit`. Anything that isn't a number becomes 0.
    public var clamped: SwipeOffset {
        func fix(_ value: Double) -> Double { value.isFinite ? min(max(value, -Self.limit), Self.limit) : 0 }
        return SwipeOffset(x: fix(x), y: fix(y))
    }

    /// `path` moved back by this offset. `keyWidth` and `rowHeight` are in the path's own units.
    public func subtracted(from path: [CGPoint], keyWidth: Double, rowHeight: Double) -> [CGPoint] {
        guard !isZero else { return path }
        let dx = x * keyWidth, dy = y * rowHeight
        return path.map { CGPoint(x: $0.x - dx, y: $0.y - dy) }
    }

    /// The same, with the row height measured from the letter centres the way the decoder does.
    public func subtracted(from path: [CGPoint], keyWidth: Double, letterCenters: [Character: CGPoint]) -> [CGPoint] {
        guard !isZero else { return path }
        let rowHeight = TemplateSwipeDecoder.rowHeight(letterCenters: letterCenters, keyWidth: keyWidth)
        return subtracted(from: path, keyWidth: keyWidth, rowHeight: rowHeight)
    }
}

/// One practice swipe, in units that don't depend on the screen: x in key pitches (key plus gap), y in
/// row heights. Only our fixed practice words are ever recorded, never typed text.
public struct PracticeSwipe: Codable, Sendable, Equatable {
    public var word: String
    public var points: [CGPoint]
    /// Letter centres in the same units, by lowercase letter.
    public var centers: [String: CGPoint]
    /// Seconds since the finger landed, one for each point.
    public var times: [Double]

    public init(word: String, points: [CGPoint], centers: [String: CGPoint], times: [Double]) {
        self.word = word
        self.points = points
        self.centers = centers
        self.times = times
    }

    /// Makes one from a path in screen units, as the keyboard sees it.
    /// - Parameters:
    ///   - keyPitch: letter key width plus the gap between keys, the `keyWidth` the keyboard gives the decoder.
    public init(word: String, path: [CGPoint], times: [Double], letterCenters: [Character: CGPoint], keyPitch: Double) {
        let rowHeight = TemplateSwipeDecoder.rowHeight(letterCenters: letterCenters, keyWidth: keyPitch)
        func norm(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x / keyPitch, y: p.y / rowHeight) }
        var centers: [String: CGPoint] = [:]
        for (letter, point) in letterCenters { centers[String(letter).lowercased()] = norm(point) }
        self.init(word: word, points: path.map(norm), centers: centers, times: times)
    }
}

/// What practice found out.
public struct SwipePracticeResult: Sendable, Equatable {
    public struct Miss: Sendable, Equatable {
        public var word: String
        /// What the keyboard typed, or nil if it found nothing.
        public var cameOutAs: String?

        public init(word: String, cameOutAs: String?) {
            self.word = word
            self.cameOutAs = cameOutAs
        }
    }

    public var swipes: Int
    /// Words that came first as swiped.
    public var rightWithout: Int
    /// Words that came first with a correction taken from other swipes, so it is a fair test.
    public var rightWithCorrection: Int
    /// Where the swipes land, from all swipes that weren't wild.
    public var offset: SwipeOffset
    /// The offset when it clearly helps, otherwise zero.
    public var recommended: SwipeOffset
    /// Words still wrong with the recommended correction (or without, when there is none).
    public var stillWrong: [Miss]
    /// False when there were too few swipes to say anything.
    public var enoughSwipes: Bool

    public var gain: Int { rightWithCorrection - rightWithout }
    public var hasUsefulCorrection: Bool { !recommended.isZero }
}

public enum SwipePractice {
    /// Common words that between them start, end and pass through every area of the keyboard, with
    /// pairs that are easily mixed up. No two have the same path once double letters are dropped
    /// (so no good/god, to/too, for/four, of/off).
    public static let words: [String] = [
        "into", "info", "for", "then", "them", "our", "or", "its", "put", "pit",
        "home", "with", "what", "would", "about", "people", "where", "there", "have", "just",
        "quick", "going", "think", "please", "thanks", "maybe", "today", "your", "went", "because",
    ]

    public static let minimumSwipes = 15
    public static let minimumGain = 2
    /// A swipe that starts or ends further than this from its first or last key was a slip.
    public static let wildDistance = 1.5

    /// Units are multiplied by this so the decoder's rounding of row positions can't blur them.
    private static let scale = 100.0

    /// Where swipes land compared with their first and last keys, per axis, the median of all starts and
    /// ends. Slips are left out. Not clamped by the keyboard's own rules except to ±`SwipeOffset.limit`.
    public static func offset(of swipes: [PracticeSwipe]) -> SwipeOffset {
        var xs: [Double] = [], ys: [Double] = []
        for swipe in swipes {
            guard let first = swipe.word.first, let last = swipe.word.last,
                  let a = swipe.centers[String(first)], let b = swipe.centers[String(last)],
                  let start = swipe.points.first, let end = swipe.points.last, swipe.points.count >= 2 else { continue }
            let ds = CGPoint(x: start.x - a.x, y: start.y - a.y)
            let de = CGPoint(x: end.x - b.x, y: end.y - b.y)
            guard hypot(ds.x, ds.y) <= wildDistance, hypot(de.x, de.y) <= wildDistance else { continue }
            xs += [ds.x, de.x]
            ys += [ds.y, de.y]
        }
        return SwipeOffset(x: median(xs), y: median(ys)).clamped
    }

    /// Works out how the person lands, and whether correcting it would help. Needs the decoder the
    /// keyboard uses. The test of a correction is fair: each half of the swipes is judged with a
    /// correction taken only from the other half.
    public static func analyse(_ swipes: [PracticeSwipe], decoder: TemplateSwipeDecoder) -> SwipePracticeResult {
        let usable = swipes.filter { $0.points.count >= 2 }
        let plain = usable.map { top(of: $0, offset: .zero, decoder: decoder) }
        let rightWithout = zip(usable, plain).filter { same($0.1, $0.0.word) }.count
        guard usable.count >= minimumSwipes else {
            return SwipePracticeResult(swipes: usable.count, rightWithout: rightWithout, rightWithCorrection: rightWithout,
                                       offset: offset(of: usable), recommended: .zero,
                                       stillWrong: misses(usable, plain), enoughSwipes: false)
        }
        let even = usable.indices.filter { $0 % 2 == 0 }, odd = usable.indices.filter { $0 % 2 == 1 }
        var rightWith = 0
        for (train, test) in [(even, odd), (odd, even)] {
            let held = offset(of: train.map { usable[$0] })
            rightWith += test.filter { same(top(of: usable[$0], offset: held, decoder: decoder), usable[$0].word) }.count
        }
        let all = offset(of: usable)
        let helps = rightWith - rightWithout >= minimumGain && !all.isZero
        let recommended = helps ? all : .zero
        let final = helps ? usable.map { top(of: $0, offset: all, decoder: decoder) } : plain
        return SwipePracticeResult(swipes: usable.count, rightWithout: rightWithout, rightWithCorrection: rightWith,
                                   offset: all, recommended: recommended, stillWrong: misses(usable, final),
                                   enoughSwipes: true)
    }

    /// Apostrophes have no key, so its and it's are swiped the same way and count as the same word.
    private static func same(_ found: String?, _ word: String) -> Bool {
        found?.replacingOccurrences(of: "'", with: "") == word.replacingOccurrences(of: "'", with: "")
    }

    private static func misses(_ swipes: [PracticeSwipe], _ came: [String?]) -> [SwipePracticeResult.Miss] {
        zip(swipes, came).filter { !same($0.1, $0.0.word) }.map { .init(word: $0.0.word, cameOutAs: $0.1) }
    }

    private static func top(of swipe: PracticeSwipe, offset: SwipeOffset, decoder: TemplateSwipeDecoder) -> String? {
        var centres: [Character: CGPoint] = [:]
        for (key, point) in swipe.centers {
            guard let letter = key.first else { continue }
            centres[letter] = CGPoint(x: point.x * scale, y: point.y * scale)
        }
        // In these units a key pitch and a row height are both `scale`.
        let path = offset.subtracted(from: swipe.points, keyWidth: 1, rowHeight: 1)
            .map { CGPoint(x: $0.x * scale, y: $0.y * scale) }
        return decoder.candidates(for: path, times: swipe.times, letterCenters: centres, keyWidth: scale, limit: 1,
                                  previousWord: nil).first?.word
    }

    private static func median(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
}
