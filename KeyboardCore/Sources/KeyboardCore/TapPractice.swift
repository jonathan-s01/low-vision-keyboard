import CoreGraphics
import Foundation

/// How far a person's taps land from where they aim, as a shift for each part of the keyboard.
/// `x` has one value for the left, middle and right third, in key widths (right is positive). `y` has one
/// for each of four bands from the top, in row heights (down is positive). The keyboard takes the shift
/// off a touch before it works out which key was hit. Between the middles of two areas the shift changes
/// smoothly. All the same value is one shift for everywhere.
public struct TapCorrection: Codable, Hashable, Sendable {
    public static let zero = TapCorrection(x: [0, 0, 0], y: [0, 0, 0, 0])
    /// The most a correction may move a tap, per axis.
    public static let limit = 0.4
    public static let columns = 3
    public static let bands = 4

    public var x: [Double]
    public var y: [Double]

    public init(x: [Double], y: [Double]) {
        self.x = x
        self.y = y
    }

    /// The same shift everywhere.
    public static func uniform(x: Double, y: Double) -> TapCorrection {
        TapCorrection(x: Array(repeating: x, count: columns), y: Array(repeating: y, count: bands)).clamped
    }

    private enum CodingKeys: String, CodingKey { case x, y }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        x = (try? container.decodeIfPresent([Double].self, forKey: .x)) ?? []
        y = (try? container.decodeIfPresent([Double].self, forKey: .y)) ?? []
        self = clamped
    }

    public var isZero: Bool { clamped.x.allSatisfy { $0 == 0 } && clamped.y.allSatisfy { $0 == 0 } }

    /// The same shift in every third and every band.
    public var isUniform: Bool {
        let fixed = clamped
        return Set(fixed.x).count <= 1 && Set(fixed.y).count <= 1
    }

    /// The right number of values, each inside ±`limit`. Anything that isn't a number becomes 0.
    public var clamped: TapCorrection {
        func fix(_ values: [Double], count: Int) -> [Double] {
            (0..<count).map { index in
                guard values.indices.contains(index), values[index].isFinite else { return 0 }
                return min(max(values[index], -Self.limit), Self.limit)
            }
        }
        return TapCorrection(x: fix(x, count: Self.columns), y: fix(y, count: Self.bands))
    }

    /// The shift for a touch at a place, given as shares of the keyboard's width and height (0 to 1).
    public func offset(atX fractionX: Double, y fractionY: Double) -> (x: Double, y: Double) {
        let fixed = clamped
        return (Self.blend(fixed.x, at: fractionX), Self.blend(fixed.y, at: fractionY))
    }

    /// The values sit at the middle of their third or band and change smoothly between, so a tap
    /// near the line between two areas isn't shifted by a sudden jump.
    static func blend(_ values: [Double], at fraction: Double) -> Double {
        guard fraction.isFinite, values.count > 1 else { return values.first ?? 0 }
        let position = min(max(fraction * Double(values.count) - 0.5, 0), Double(values.count - 1))
        let low = Int(position.rounded(.down))
        let high = min(low + 1, values.count - 1)
        let share = position - Double(low)
        return values[low] * (1 - share) + values[high] * share
    }

    /// Which third or band a share of the keyboard falls in.
    public static func index(_ fraction: Double, of count: Int) -> Int {
        guard fraction.isFinite else { return 0 }
        return min(max(Int(fraction * Double(count)), 0), count - 1)
    }
}

/// A key's id, label and frame, saved so a practice tap can be judged later without the screen.
public struct TapGridKey: Codable, Equatable, Sendable {
    public var id: String
    public var label: String
    public var weight: Double
    public var isSpace: Bool
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
}

/// The keys of one page as they were drawn during practice.
public struct TapGrid: Codable, Equatable, Sendable {
    public var page: String
    public var width: Double
    public var height: Double
    public var keys: [TapGridKey]

    public init(page: KeyboardPage, geometry: KeyboardGeometry) {
        self.page = page.rawValue
        width = geometry.size.width
        height = geometry.size.height
        keys = geometry.keys.map {
            TapGridKey(id: $0.key.id, label: $0.key.label, weight: $0.key.width, isSpace: $0.key.action == .space,
                       x: $0.frame.minX, y: $0.frame.minY, width: $0.frame.width, height: $0.frame.height)
        }
    }

    /// Geometry with the same ids and frames, which finds keys the way the keyboard does.
    public var geometry: KeyboardGeometry {
        let placed = keys.enumerated().map { index, key in
            PlacedKey(key: Key(id: key.id, label: key.label, spokenName: key.label,
                               action: key.isSpace ? .space : .character(key.id), category: .action, width: key.weight),
                      position: KeyPosition(row: 0, column: index),
                      frame: CGRect(x: key.x, y: key.y, width: key.width, height: key.height))
        }
        return KeyboardGeometry(size: CGSize(width: width, height: height), keys: placed)
    }
}

/// One practice tap: which key was asked for and where the finger landed, in points inside that page's grid.
/// Only our fixed targets are ever recorded, never typed text.
public struct PracticeTap: Codable, Equatable, Sendable {
    public var page: String
    public var key: String
    public var x: Double
    public var y: Double

    public init(page: KeyboardPage, key: String, point: CGPoint) {
        self.page = page.rawValue
        self.key = key
        x = point.x
        y = point.y
    }
}

/// Everything a practice run saves.
public struct TapPracticeData: Codable, Equatable, Sendable {
    public var grids: [TapGrid]
    public var taps: [PracticeTap]

    public init(grids: [TapGrid] = [], taps: [PracticeTap] = []) {
        self.grids = grids
        self.taps = taps
    }

    public var isEmpty: Bool { taps.isEmpty }
}

/// A key to tap in practice.
public struct TapTarget: Hashable, Sendable {
    public let page: KeyboardPage
    public let keyID: String
}

/// What tap practice found out.
public struct TapPracticeResult: Sendable, Equatable {
    public enum Kind: Sendable, Equatable { case none, uniform, byArea }

    /// A tap that hit another key.
    public struct Miss: Sendable, Equatable {
        public var aimedAt: String
        /// What it hit, or nil if it landed on no key.
        public var hit: String?

        public init(aimedAt: String, hit: String?) {
            self.aimedAt = aimedAt
            self.hit = hit
        }
    }

    public var taps: Int
    /// Taps that hit the wrong key, as they landed.
    public var wrongWithout: Int
    /// The same with a correction taken from other taps, so it is a fair test.
    public var wrongWithCorrection: Int
    /// Where taps land overall, from taps that weren't slips.
    public var offset: SwipeOffset
    /// Where taps land in the left, middle and right third. Nil with too few taps there.
    public var thirds: [SwipeOffset?]
    /// The same for the four bands from the top of the keyboard.
    public var bands: [SwipeOffset?]
    /// The correction when it clearly helps, otherwise zero.
    public var recommended: TapCorrection
    public var kind: Kind
    /// Taps still on the wrong key with the recommended correction (or without, when there is none).
    public var stillWrong: [Miss]
    /// Keys hit by mistake most often, most first, only those hit more than once.
    public var hitByMistake: [(label: String, count: Int)]
    /// False when there were too few taps to say anything.
    public var enoughTaps: Bool

    public var gain: Int { wrongWithout - wrongWithCorrection }
    public var hasUsefulCorrection: Bool { !recommended.isZero }

    public static func == (a: TapPracticeResult, b: TapPracticeResult) -> Bool {
        a.taps == b.taps && a.wrongWithout == b.wrongWithout && a.wrongWithCorrection == b.wrongWithCorrection
            && a.offset == b.offset && a.thirds == b.thirds && a.bands == b.bands && a.recommended == b.recommended
            && a.kind == b.kind && a.stillWrong == b.stillWrong && a.enoughTaps == b.enoughTaps
            && a.hitByMistake.map(\.label) == b.hitByMistake.map(\.label)
    }
}

public enum TapPractice {
    /// About 40 keys that between them cover every area of every page, with pairs that are easily mixed up
    /// (? and !, . and ,, 1 and 0). Letters first, spread across the keyboard, then the page keys, then
    /// numbers and symbols.
    public static let targets: [TapTarget] = {
        let letters = "qpalzmeoskxnwidjcbruthfygv".map { TapTarget(page: .letters, keyID: String($0)) }
        let bottom = ["space", "backspace", "page.numbers"].map { TapTarget(page: .letters, keyID: $0) }
        let numbers = ["1", "0", "5", "-", "/", "@", ".", ",", "?", "!", "'"].map { TapTarget(page: .numbers, keyID: $0) }
        let symbols = ["[", "…"].map { TapTarget(page: .symbols, keyID: $0) }
        return letters + bottom + numbers + symbols
    }()

    public static let minimumTaps = 20
    /// How many fewer wrong keys a correction must give, on taps it wasn't worked out from.
    public static let minimumGain = 3
    /// A by-area correction must also beat the single shift by this many.
    public static let minimumAreaGain = 3
    /// A third or band needs this many taps to be shown on its own in the result.
    public static let minimumPerArea = 4
    /// How many taps' worth of the overall figure an area's own figure is mixed with.
    static let pseudoTaps = 2.0
    /// A tap further than this from the middle of its key was a slip, and is left out of the average.
    public static let wildDistance = 1.5
    /// Keys wider than this (space, delete, 123) are left out of the average: landing anywhere on them is fine.
    public static let widestForAverage = 1.3

    private struct Sample {
        var tap: PracticeTap
        var geometry: KeyboardGeometry
        var target: PlacedKey
        var dx: Double
        var dy: Double
        var fraction: CGPoint
        var counts: Bool

        var point: CGPoint { CGPoint(x: tap.x, y: tap.y) }

        func hit(_ correction: TapCorrection) -> PlacedKey? { geometry.key(at: point, correctedBy: correction) }
        func isRight(_ correction: TapCorrection) -> Bool { hit(correction)?.key.id == target.key.id }
    }

    private static func samples(_ data: TapPracticeData) -> [Sample] {
        var geometries: [String: KeyboardGeometry] = [:]
        for grid in data.grids { geometries[grid.page] = grid.geometry }
        return data.taps.compactMap { tap in
            guard let geometry = geometries[tap.page], geometry.size.width > 0, geometry.size.height > 0,
                  let target = geometry.keys.first(where: { $0.key.id == tap.key }) else { return nil }
            let units = geometry.tapUnits
            guard units.width > 0, units.height > 0 else { return nil }
            let dx = (tap.x - target.frame.midX) / units.width
            let dy = (tap.y - target.frame.midY) / units.height
            guard dx.isFinite, dy.isFinite else { return nil }
            return Sample(tap: tap, geometry: geometry, target: target, dx: dx, dy: dy,
                          fraction: CGPoint(x: tap.x / geometry.size.width, y: tap.y / geometry.size.height),
                          counts: hypot(dx, dy) <= wildDistance && target.key.width <= widestForAverage)
        }
    }

    /// Where taps land compared with the middle of their keys, the median per axis. Slips and wide keys
    /// are left out. Clamped to ±`TapCorrection.limit`.
    public static func offset(of data: TapPracticeData) -> SwipeOffset {
        average(samples(data).filter(\.counts))
    }

    private static func average(_ samples: [Sample]) -> SwipeOffset {
        SwipeOffset(x: median(samples.map(\.dx)), y: median(samples.map(\.dy))).clamped
    }

    private static func fit(_ samples: [Sample], byArea: Bool) -> TapCorrection {
        let usable = samples.filter(\.counts)
        let overall = average(usable)
        guard byArea else { return .uniform(x: overall.x, y: overall.y) }
        // An area with few taps leans towards the overall figure, so a few odd taps can't swing it.
        func shrunk(_ here: [Sample], overall: Double, _ value: (Sample) -> Double) -> Double {
            guard !here.isEmpty else { return overall }
            let weight = Double(here.count) / (Double(here.count) + pseudoTaps)
            return overall + weight * (median(here.map(value)) - overall)
        }
        let xs = (0..<TapCorrection.columns).map { column in
            shrunk(usable.filter { TapCorrection.index($0.fraction.x, of: TapCorrection.columns) == column },
                   overall: overall.x, \.dx)
        }
        let ys = (0..<TapCorrection.bands).map { band in
            shrunk(usable.filter { TapCorrection.index($0.fraction.y, of: TapCorrection.bands) == band },
                   overall: overall.y, \.dy)
        }
        return TapCorrection(x: xs, y: ys).clamped
    }

    /// Works out how the person lands, and whether correcting it would help. The test of a correction is
    /// fair: each half of the taps is judged with a correction taken only from the other half. A shift that
    /// differs by area is chosen only if it clearly beats the single shift.
    public static func analyse(_ data: TapPracticeData) -> TapPracticeResult {
        let all = samples(data)
        let zero = TapCorrection.zero
        let wrongWithout = all.filter { !$0.isRight(zero) }.count
        let counted = all.filter(\.counts)
        func part(_ keep: (Sample) -> Bool) -> SwipeOffset? {
            let here = counted.filter(keep)
            return here.count >= minimumPerArea ? average(here) : nil
        }
        let thirds = (0..<TapCorrection.columns).map { column in
            part { TapCorrection.index($0.fraction.x, of: TapCorrection.columns) == column }
        }
        let bands = (0..<TapCorrection.bands).map { band in
            part { TapCorrection.index($0.fraction.y, of: TapCorrection.bands) == band }
        }
        let overall = average(counted)
        func result(_ correction: TapCorrection, _ kind: TapPracticeResult.Kind, fair: Int, enough: Bool) -> TapPracticeResult {
            let misses = all.filter { !$0.isRight(correction) }
            var mistakes: [String: Int] = [:]
            for miss in misses { if let hit = miss.hit(correction) { mistakes[hit.key.label, default: 0] += 1 } }
            let often = mistakes.filter { $0.value > 1 }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }
                .map { (label: $0.key, count: $0.value) }
            return TapPracticeResult(
                taps: all.count, wrongWithout: wrongWithout, wrongWithCorrection: fair, offset: overall,
                thirds: thirds, bands: bands, recommended: correction, kind: kind,
                stillWrong: misses.map { .init(aimedAt: $0.target.key.label, hit: $0.hit(correction)?.key.label) },
                hitByMistake: often, enoughTaps: enough)
        }
        guard all.count >= minimumTaps else {
            return result(zero, .none, fair: wrongWithout, enough: false)
        }
        let even = all.indices.filter { $0 % 2 == 0 }.map { all[$0] }
        let odd = all.indices.filter { $0 % 2 == 1 }.map { all[$0] }
        func wrongWhenFitted(byArea: Bool) -> Int {
            var wrong = 0
            for (train, test) in [(even, odd), (odd, even)] {
                let held = fit(train, byArea: byArea)
                wrong += test.filter { !$0.isRight(held) }.count
            }
            return wrong
        }
        let uniformWrong = wrongWhenFitted(byArea: false)
        let areaWrong = wrongWhenFitted(byArea: true)
        let uniformGain = wrongWithout - uniformWrong, areaGain = wrongWithout - areaWrong
        if areaGain >= minimumGain, areaGain - max(uniformGain, 0) >= minimumAreaGain {
            let correction = fit(all, byArea: true)
            if !correction.isZero { return result(correction, .byArea, fair: areaWrong, enough: true) }
        }
        if uniformGain >= minimumGain {
            let correction = fit(all, byArea: false)
            if !correction.isZero { return result(correction, .uniform, fair: uniformWrong, enough: true) }
        }
        return result(zero, .none, fair: wrongWithout, enough: true)
    }

    private static func median(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
}
