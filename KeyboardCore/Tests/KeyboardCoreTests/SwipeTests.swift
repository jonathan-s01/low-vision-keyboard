import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

// Every swipe in this file is made up by SwipeMaker. Real fingers are different, so these
// numbers say the decoder works, not how well it will do on a phone.

struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func gaussian() -> Double {
        let u = max(unit(), 1e-12), v = unit()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}

/// Noise sizes are fractions of a key: sideways in key widths, up and down in key heights.
struct Noise {
    var vertex = 0.0     // random shift of each letter's point
    var cut = 0.0        // how far corners are pulled in, 0 to 1
    var endpoint = 0.0   // extra shift of the first and last points
    static let none = Noise()
    static let mild = Noise(vertex: 0.12, cut: 0.15, endpoint: 0.15)
    static let medium = Noise(vertex: 0.2, cut: 0.3, endpoint: 0.25)
}

struct Setup {
    let geometry: KeyboardGeometry
    let centers: [Character: CGPoint]
    let keyWidth: Double
    let keyHeight: Double

    init(width: Double, height: Double) {
        self.init(layout: .letters, width: width, height: height)
    }

    init(layout: KeyboardLayout, width: Double, height: Double) {
        geometry = KeyboardGeometry(layout: layout, size: CGSize(width: width, height: height), spacing: 6)
        centers = geometry.letterCenters
        let letter = geometry.keys.first { $0.key.action == .character("e") }!.frame
        keyWidth = letter.width
        keyHeight = letter.height
    }

    /// A finger path through the word's letters, a point about every tenth of a key.
    func swipe(_ word: String, noise: Noise, rng: inout SeededGenerator, scale: Double = 1) -> [CGPoint] {
        var keys: [Character] = []
        for c in word.lowercased() where c != "'" && c != keys.last { keys.append(c) }
        var corners = keys.compactMap { centers[$0] }.enumerated().map { index, point in
            let edge = (index == 0 || index == keys.count - 1) ? noise.endpoint : 0
            return CGPoint(x: point.x + (rng.gaussian() * (noise.vertex + edge)) * keyWidth,
                           y: point.y + (rng.gaussian() * (noise.vertex + edge)) * keyHeight)
        }
        if noise.cut > 0, corners.count > 2 {
            for i in 1..<(corners.count - 1) {
                let mid = CGPoint(x: (corners[i - 1].x + corners[i + 1].x) / 2,
                                  y: (corners[i - 1].y + corners[i + 1].y) / 2)
                corners[i] = CGPoint(x: corners[i].x + (mid.x - corners[i].x) * noise.cut,
                                     y: corners[i].y + (mid.y - corners[i].y) * noise.cut)
            }
        }
        var points = [corners[0]]
        for i in 1..<max(corners.count, 1) {
            let a = corners[i - 1], b = corners[i]
            let steps = max(Int(hypot(b.x - a.x, b.y - a.y) / (keyWidth * 0.1)), 1)
            for s in 1...steps {
                let t = Double(s) / Double(steps)
                points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        return points.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }
    }
}

let setups = [(name: "430x320", Setup(width: 430, height: 320)),
              (name: "430x420", Setup(width: 430, height: 420)),
              (name: "1024x400", Setup(width: 1024, height: 400))]

let decoder: TemplateSwipeDecoder = {
    do { return try TemplateSwipeDecoder.bundled() } catch { fatalError("\(error)") }
}()

/// The most frequent words of three letters or more, letters only.
let plainWords: [String] = decoder.words.filter { $0.count >= 3 && $0.allSatisfy { $0.isASCII && $0.isLowercase } }
let benchmarkWords: [String] = Array(plainWords.prefix(500))
/// Every ninth word from ranks 500 to 5,000.
let lessCommonWords: [String] = stride(from: 500, to: 5000, by: 9).map { plainWords[$0] }

struct Rates { var top1 = 0.0, top3 = 0.0 }

#if DEBUG
/// Debug builds decode about 40 times slower, so they only smoke-test a sample with looser floors.
let sampleStride = 25
let floorSlack = 0.15
#else
let sampleStride = 1
let floorSlack = 0.0
#endif

func measure(_ decoder: TemplateSwipeDecoder, _ setup: Setup, noise: Noise, seed: UInt64,
             words benchmarkWords: [String] = benchmarkWords) -> Rates {
    var rng = SeededGenerator(seed: seed)
    var one = 0, three = 0, counted = 0
    let benchmarkWords = stride(from: 0, to: benchmarkWords.count, by: sampleStride).map { benchmarkWords[$0] }
    for word in benchmarkWords {
        let path = setup.swipe(word, noise: noise, rng: &rng)
        // Words that are never suggested can't be found. The path is still made, so every other
        // word gets the same noise as before.
        if decoder.neverSuggest.contains(word.lowercased()) { continue }
        counted += 1
        let found = decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3)
        if found.first?.word == word { one += 1 }
        if found.contains(where: { $0.word == word }) { three += 1 }
    }
    let n = Double(max(counted, 1))
    return Rates(top1: Double(one) / n, top3: Double(three) / n)
}

@Suite struct SwipeTests {
    func top(_ word: String, _ setup: Setup, noise: Noise = .none, seed: UInt64 = 7, limit: Int = 3) -> [String] {
        var rng = SeededGenerator(seed: seed)
        let path = setup.swipe(word, noise: noise, rng: &rng)
        return decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: limit).map(\.word)
    }

    /// Tuned on seeds 1 to 3 and on real swipes. This runs seeds 11 to 13, one per geometry.
    /// Set A is the 500 most frequent words, set B every ninth word from ranks 500 to 5,000.
    @Test func benchmarkOnUnseenSeeds() {
        let floors: [(String, Noise, a1: Double, a3: Double, b1: Double, b3: Double)] = [
            ("none", .none, 0.97, 0.99, 0.95, 0.99), ("mild", .mild, 0.83, 0.95, 0.69, 0.88),
        ]
        for (index, (name, setup)) in setups.enumerated() {
            for (label, noise, a1, a3, b1, b3) in floors {
                let a = measure(decoder, setup, noise: noise, seed: UInt64(11 + index))
                let b = measure(decoder, setup, noise: noise, seed: UInt64(11 + index), words: lessCommonWords)
                print("BENCH \(name) \(label) A \(String(format: "%.3f/%.3f", a.top1, a.top3)) B \(String(format: "%.3f/%.3f", b.top1, b.top3))")
                #expect(a.top1 >= a1 - floorSlack && a.top3 >= a3 - floorSlack, "\(name) \(label) set A")
                #expect(b.top1 >= b1 - floorSlack && b.top3 >= b3 - floorSlack, "\(name) \(label) set B")
            }
        }
    }

    @Test func exactPathsWinUnlessTheTemplateIsShared() {
        for (name, setup) in setups {
            for word in ["coffee", "swipe", "hello", "keyboard", "thanks", "tomorrow", "because", "their", "people"] {
                // "coffee" and "code" differ by one neighbouring key, so either may come first. So do
                // "swipe" and the much commoner "store", which run along the top row.
                let found = top(word, setup)
                #expect(["coffee", "swipe"].contains(word) ? found.contains(word) : found.first == word, "\(name) \(word) \(found)")
            }
        }
    }

    @Test func wordsWithTheSameTemplateAreBothOffered() {
        let setup = setups[0].1
        for (a, b) in [("well", "we'll"), ("to", "too"), ("its", "it's"), ("were", "we're")] {
            let found = top(a, setup, limit: 3)
            #expect(found.contains(a) && found.contains(b), "\(a) \(b) \(found)")
        }
    }

    /// "into" with the corner at T pulled some of the way down to F.
    private func into(_ setup: Setup, pulled: Double, down: Double = 0) -> [CGPoint] {
        let t = setup.centers["t"]!, f = setup.centers["f"]!
        let corners = [setup.centers["i"]!, setup.centers["n"]!,
                       CGPoint(x: t.x + (f.x - t.x) * pulled, y: t.y + (f.y - t.y) * pulled), setup.centers["o"]!]
        var path = [corners[0]]
        for (a, b) in zip(corners, corners.dropFirst()) {
            for step in 1...20 {
                let part = Double(step) / 20
                path.append(CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part))
            }
        }
        return path.map { CGPoint(x: $0.x, y: $0.y + down * setup.keyHeight) }
    }

    @Test func intoBeatsInfoUntilTheCornerIsNearlyAtF() {
        for (name, setup) in setups {
            func first(_ pulled: Double, down: Double = 0) -> String? {
                decoder.candidates(for: into(setup, pulled: pulled, down: down), letterCenters: setup.centers,
                                   keyWidth: setup.keyWidth, limit: 3).first?.word
            }
            print("INTO \(name)", stride(from: 0.0, through: 1, by: 0.1).map { first($0) ?? "-" },
                  "low", stride(from: 0.0, through: 1, by: 0.1).map { first($0, down: 0.15) ?? "-" })
            for pulled in [0, 0.2, 0.4, 0.5] { #expect(first(pulled) == "into", "\(name) \(pulled)") }
            #expect(first(1) == "info", "\(name)")
        }
    }

    /// Slowing down at a letter is a sign it was meant.
    @Test func slowingDownAtALetterFavoursIt() {
        let setup = setups[0].1
        // P to T passes over O, I and U, so "pot", "pit" and "put" share one straight path.
        let p = setup.centers["p"]!, t = setup.centers["t"]!
        let path = (0...60).map { CGPoint(x: p.x + (t.x - p.x) * Double($0) / 60, y: p.y) }
        func first(_ times: [Double]?) -> [SwipeCandidate] {
            decoder.candidates(for: path, times: times, letterCenters: setup.centers, keyWidth: setup.keyWidth,
                               limit: 6, previousWord: nil)
        }
        for (letter, word) in [("o", "pot"), ("i", "pit"), ("u", "put")] {
            let x = setup.centers[Character(letter)]!.x
            var now = 0.0
            let times = path.map { point -> Double in
                now += abs(point.x - x) < setup.keyWidth * 0.2 ? 0.06 : 0.008
                return now
            }
            let found = first(times).map(\.word).filter { ["pot", "pit", "put"].contains($0) }
            #expect(found.first == word, "\(word) \(found)")
        }
        #expect(first([0, 1]) == first(nil))  // The wrong number of times is ignored.
        #expect(first([Double](repeating: 5, count: path.count)) == first(nil))
    }

    @Test func aDeletedWordDropsDownTheList() {
        let list = [SwipeCandidate(word: "info", score: 5), SwipeCandidate(word: "into", score: 4.5),
                    SwipeCandidate(word: "onto", score: 1)]
        #expect(SwipeRetry.rerank(list, rejected: []).map(\.word) == ["info", "into", "onto"])
        #expect(SwipeRetry.rerank(list, rejected: ["Info"]).map(\.word) == ["into", "info", "onto"])
        #expect(SwipeRetry.rerank(list, rejected: ["info", "into"]).map(\.word) == ["info", "into", "onto"])
        let clear = [SwipeCandidate(word: "info", score: 9), SwipeCandidate(word: "into", score: 4)]
        #expect(SwipeRetry.rerank(clear, rejected: ["info"]).first?.word == "info")
    }

    @Test func straightSwipesOfCommonWords() {
        for (_, setup) in setups {
            for word in ["the", "would", "people", "because", "through", "water", "quick"] {
                #expect(top(word, setup).contains(word), "\(word)")
            }
            #expect(top("because", setup).first == "because")
        }
    }

    @Test func tallKeysStillDecode() {
        let tall = Setup(width: 430, height: 420)
        #expect(tall.keyHeight > tall.keyWidth * 2)
        var hits = 0, total = 0
        for word in ["keyboard", "swipe", "morning", "between", "people", "because"] {
            for seed in 1...5 as ClosedRange<UInt64> {
                total += 1
                if top(word, tall, noise: .mild, seed: seed).contains(word) { hits += 1 }
            }
        }
        #expect(Double(hits) / Double(total) >= 0.7, "\(hits) of \(total)")
    }

    @Test func contractionsKeepTheirApostrophe() {
        let setup = setups[0].1
        for word in ["don't", "I'm", "can't", "it's", "you're", "didn't", "I'll", "they're"] {
            #expect(top(word, setup).contains(word), "\(word)")
        }
        #expect(top("don't", setup).first == "don't")
    }

    @Test func doubledLettersAreCollapsed() {
        let setup = setups[1].1
        for word in ["hello", "good", "see", "all", "little", "balloon"] {
            #expect(top(word, setup).contains(word), "\(word)")
        }
    }

    @Test func oneKeyWordsMatchAWiggleOnThatKey() {
        let setup = setups[0].1
        let small = TemplateSwipeDecoder(words: ["mm", "the"])
        let m = setup.centers["m"]!
        let path = (0...10).map { CGPoint(x: m.x + (Double($0 % 2) - 0.5) * setup.keyWidth * 0.1, y: m.y) }
        let found = small.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3)
        #expect(found.map(\.word) == ["mm"])
    }

    @Test func emptySinglePointAndTinyPathsGiveNothing() {
        let setup = setups[0].1
        let c = setup.centers["t"]!
        func run(_ path: [CGPoint]) -> [SwipeCandidate] {
            decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3)
        }
        #expect(run([]).isEmpty)
        #expect(run([c]).isEmpty)
        #expect(run([c, CGPoint(x: c.x + 1, y: c.y)]).isEmpty)
        #expect(decoder.candidates(for: [c, c], letterCenters: [:], keyWidth: setup.keyWidth, limit: 3).isEmpty)
        #expect(decoder.candidates(for: [c, setup.centers["h"]!], letterCenters: setup.centers, keyWidth: 0, limit: 3).isEmpty)
    }

    @Test func screenSizeDoesNotChangeTheResult() {
        let small = Setup(width: 430, height: 320)
        var rng = SeededGenerator(seed: 5)
        let path = small.swipe("morning", noise: .mild, rng: &rng)
        let base = decoder.candidates(for: path, letterCenters: small.centers, keyWidth: small.keyWidth, limit: 5)
        for factor in [0.5, 2.5] {
            let centers = small.centers.mapValues { CGPoint(x: $0.x * factor, y: $0.y * factor) }
            let scaled = decoder.candidates(for: path.map { CGPoint(x: $0.x * factor, y: $0.y * factor) },
                                            letterCenters: centers, keyWidth: small.keyWidth * factor, limit: 5)
            #expect(scaled.map(\.word) == base.map(\.word))
            for (a, b) in zip(base, scaled) { #expect(abs(a.score - b.score) < 1e-6) }
        }
    }

    @Test func listAndIndexAreSmall() throws {
        #expect(decoder.wordCount > 49_000)
        #expect(decoder.words.contains("I'm") && decoder.words.contains("I"))
        #expect(decoder.approximateMemoryBytes < 8_000_000)
        let start = Date()
        _ = try TemplateSwipeDecoder.bundled()
        print("LOAD seconds \(Date().timeIntervalSince(start)) bytes \(decoder.approximateMemoryBytes)")
    }

    @Test func decodingIsFast() {
        let setup = setups[1].1
        var rng = SeededGenerator(seed: 9)
        let paths = benchmarkWords.prefix(100 / sampleStride).map { setup.swipe($0, noise: .mild, rng: &rng) }
        let start = Date()
        for path in paths {
            _ = decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 4)
        }
        let each = Date().timeIntervalSince(start) / Double(paths.count)
        print("DECODE ms \(each * 1000)")
        #if !DEBUG
        #expect(each < 0.05)
        #endif
    }
}

/// Sweeps tuning values on the console. Runs only when TUNE is set; REAL=tune|held with FUTO_DIR scores real swipes.
@Suite struct TuningHarness {
    @Test func tune() throws {
        guard let spec = ProcessInfo.processInfo.environment["TUNE"] else { return }
        var t = TemplateSwipeDecoder.Tuning()
        for item in spec.split(separator: ",") {
            let kv = item.split(separator: "="); let v = kv.count > 1 ? Double(kv[1])! : 0
            switch kv[0] {
            case "fw": t.frequencyWeight = v
            case "bw": t.bigramWeight = v
            case "bm": t.bigramMix = v
            case "ps": t.passSpeed = v
            case "sf": t.slowFit = v
            case "pl": t.perLetter = v
            case "ek": t.endKeys = Int(v)
            case "er": t.endReach = v
            default: break
            }
        }
        let seeds: [UInt64] = (ProcessInfo.processInfo.environment["SEEDS"] ?? "1,2,3").split(separator: ",").map { UInt64($0)! }
        let d = try TemplateSwipeDecoder.bundled(tuning: t)
        if let part = ProcessInfo.processInfo.environment["REAL"], let dir = ProcessInfo.processInfo.environment["FUTO_DIR"] {
            let known = Set(d.words.map { $0.lowercased().filter { $0 != "'" } })
            func isKnown(_ w: String) -> Bool { known.contains(w.lowercased().filter { $0 != "'" }) }
            struct Layout: Decodable { struct K: Decodable { let letter: String, cx: Double, cy: Double }; let keys: [K] }
            let layout = try JSONDecoder().decode(Layout.self, from: Data(contentsOf: URL(fileURLWithPath: dir + "/qwerty.json")))
            let text = try String(contentsOfFile: dir + "/\(part).tsv", encoding: .utf8)
            var n = 0, missing = 0, in1 = 0, in3 = 0, all1 = 0, all3 = 0
            var misses: [String] = []
            // PREV=0 leaves the previous word out. KEYW scales the key width passed in (1 is the pitch).
            let usePrevious = ProcessInfo.processInfo.environment["PREV"] != "0"
            let keyWidthScale = Double(ProcessInfo.processInfo.environment["KEYW"] ?? "") ?? 1
            let maxCount = Int(ProcessInfo.processInfo.environment["MAXN"] ?? "") ?? Int.max
            var took: [Double] = []
            for row in text.split(separator: "\n") {
                let f = row.split(separator: "\t", omittingEmptySubsequences: false)
                let w = Double(f[2])!, h = Double(f[3])!
                var word = String(f[1]); if word == "i" { word = "I" }
                if word == "i'm" { word = "I'm" }
                if Double(f[4])! >= 100_000 { continue }  // The site marked the swipe invalid.
                var times: [Double] = []
                let path = f[5].split(separator: " ").map { pair -> CGPoint in
                    let c = pair.split(separator: ",")
                    if c.count > 2 { times.append(Double(c[2])! / 1000) }
                    return CGPoint(x: Double(c[0])! * w, y: Double(c[1])! * h) }
                var centers: [Character: CGPoint] = [:]
                for k in layout.keys { centers[k.letter.first!] = CGPoint(x: k.cx * w, y: k.cy * h) }
                n += 1; if n > maxCount { break }
                let start = Date()
                // Files from make_futo_tsv.py end with the sentence and the word's place in it.
                var previousWord: String?
                if usePrevious, f.count >= 8, let place = Int(f[7]), place > 0 {
                    let sentence = f[6].split(separator: " ")
                    if place <= sentence.count { previousWord = String(sentence[place - 1]) }
                }
                let found = d.candidates(for: path, times: times.count == path.count ? times : nil,
                                         letterCenters: centers, keyWidth: 0.1 * w * keyWidthScale, limit: 3,
                                         previousWord: previousWord).map(\.word)
                took.append(Date().timeIntervalSince(start))
                // The dataset's sentences have no apostrophes, so "dont" counts as a hit for "don't".
                func plain(_ w: String) -> String { w.lowercased().filter { $0 != "'" } }
                let hit1 = found.first.map { plain($0) == plain(word) } ?? false
                let hit3 = found.contains { plain($0) == plain(word) }
                if hit1 { all1 += 1 }; if hit3 { all3 += 1 }
                if isKnown(word) { if hit1 { in1 += 1 }; if hit3 { in3 += 1 } } else { missing += 1 }
                if misses.count < 60, isKnown(word), !hit3 { misses.append("\(word)->\(found.first ?? "-")") }
            }
            let total = Double(min(n, maxCount)), inVocab = total - Double(missing)
            print(String(format: "REAL %@ %@ n %d missing %.3f all %.3f/%.3f invocab %.3f/%.3f ms avg %.2f worst %.1f", part, spec, Int(total), Double(missing) / total, Double(all1) / total, Double(all3) / total, Double(in1) / inVocab, Double(in3) / inVocab, took.reduce(0, +) / Double(took.count) * 1000, (took.max() ?? 0) * 1000), misses.joined(separator: " "))
            return
        }
        var line = ""
        var total = 0.0
        let begin = Date()
        for (set, words) in [("A", benchmarkWords), ("B", lessCommonWords)] {
            for (label, noise) in [("none", Noise.none), ("mild", .mild), ("med", .medium)] {
                var r1 = 0.0, r3 = 0.0
                for seed in seeds { let r = measure(d, setups[0].1, noise: noise, seed: seed, words: words); r1 += r.top1; r3 += r.top3 }
                r1 /= Double(seeds.count); r3 /= Double(seeds.count)
                if label != "none" { total += r1 + r3 }
                line += String(format: " %@%@ %.3f/%.3f", set, label, r1, r3)
            }
        }
        print("TUNE \(spec) total \(String(format: "%.3f", total))\(line) secs \(Int(Date().timeIntervalSince(begin)))")
    }
}

@Suite struct NeverSuggestSwipeTests {
    @Test func blockedWordsAreNeverCandidates() {
        let setup = setups[0].1
        let entries: [(word: String, logCount: Double)] = [("duck", 15), ("fuck", 16), ("the", 20)]
        var rng = SeededGenerator(seed: 7)
        let path = setup.swipe("fuck", noise: .none, rng: &rng)
        let unfiltered = TemplateSwipeDecoder(words: entries)
        let filtered = TemplateSwipeDecoder(words: entries, neverSuggest: ["Fuck"])
        let before = unfiltered.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3).map(\.word)
        let after = filtered.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3).map(\.word)
        #expect(before.contains("fuck"))
        #expect(!after.contains("fuck"), "\(after)")
    }

    @Test func ownWordsAreSuggestedEvenIfFiltered() throws {
        let own = try TemplateSwipeDecoder.bundled(extraWords: ["Dick"])
        #expect(!own.neverSuggest.contains("dick"))
        #expect(own.neverSuggest.contains("shit"))
        let setup = setups[0].1
        var rng = SeededGenerator(seed: 7)
        let path = setup.swipe("dick", noise: .none, rng: &rng)
        let found = own.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 3).map(\.word)
        #expect(found.contains("Dick"), "\(found)")
    }

    /// The person's own words once switched off the word-pair data without a sign.
    @Test func ownWordsKeepWordPairs() throws {
        let plain = try TemplateSwipeDecoder.bundled()
        let own = try TemplateSwipeDecoder.bundled(extraWords: ["Zorvex", "Dick"])
        let position = try #require(plain.words.firstIndex(of: "you"))
        let expected = try #require(plain.bigrams?.context(previousWord: "thank")?.cost(of: position))
        #expect(own.words[position] == "you")
        #expect(own.bigrams?.context(previousWord: "thank")?.cost(of: position) == expected)
    }

    @Test func bundledListIsLoadedAndKnown() {
        let blocked = decoder.neverSuggest
        #expect(blocked.contains("fuck"))
        #expect(blocked.contains("shit"))
        let known = Set(decoder.words.map { $0.lowercased() })
        #expect(blocked.isSubset(of: known), "\(blocked.subtracting(known).sorted())")
        // Everyday, medical and news words stay.
        for word in ["sex", "penis", "vagina", "butt", "escort", "rape", "damn", "crap", "hell", "pussycat"] {
            #expect(!blocked.contains(word), "\(word) is blocked")
        }
    }
}
