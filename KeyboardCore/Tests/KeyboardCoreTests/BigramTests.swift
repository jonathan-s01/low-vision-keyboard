import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

@Suite struct BigramTests {
    let setup = setups[0].1
    let decoder: TemplateSwipeDecoder = {
        do { return try TemplateSwipeDecoder.bundled() } catch { fatalError("\(error)") }
    }()

    func swipes(_ word: String, count: Int, noise: Noise) -> [[CGPoint]] {
        (0..<count).map { seed in
            var rng = SeededGenerator(seed: UInt64(100 + seed))
            return setup.swipe(word, noise: noise, rng: &rng)
        }
    }

    func words(_ path: [CGPoint], previous: String?, limit: Int = 3) -> [String] {
        decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: limit,
                           previousWord: previous).map(\.word)
    }

    @Test func bundledTableLoadsAndIsSmall() throws {
        let model = try #require(decoder.bigrams)
        #expect(model.pairCount > 200_000)
        let size = try #require(Bundle.module.url(forResource: "bigrams", withExtension: "bin")
            .flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int })
        #expect(size < 1_500_000)
        let you = try #require(decoder.words.firstIndex(of: "you"))
        let of = try #require(decoder.words.firstIndex(of: "of"))
        let context = try #require(model.context(previousWord: "thank"))
        #expect(context.cost(of: you)! < 1.5)  // "thank you" is more than a fifth of what follows "thank"
        #expect(context.cost(of: of) == nil)
    }

    @Test func withoutAPreviousWordNothingChanges() {
        var off = TemplateSwipeDecoder.Tuning()
        off.bigramWeight = 0
        let plain = try! TemplateSwipeDecoder.bundled(tuning: off)
        for word in ["you", "there", "going", "weather"] {
            for path in swipes(word, count: 4, noise: .medium) {
                let a = decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 5)
                let b = decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 5,
                                           previousWord: nil)
                let c = plain.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 5,
                                         previousWord: "thank")
                #expect(a == b)
                #expect(a == c)
            }
        }
    }

    @Test func thankIsFollowedByYou() {
        // Sloppy swipes of "you" that the shape alone gets wrong should come out right after "thank".
        var fixed = 0, broken = 0
        for path in swipes("you", count: 120, noise: .medium) {
            let before = words(path, previous: nil, limit: 1).first
            let after = words(path, previous: "thank", limit: 1).first
            if before != "you", after == "you" { fixed += 1 }
            if before == "you", after != "you" { broken += 1 }
        }
        #expect(fixed >= 3)
        #expect(fixed > broken * 3)
    }

    @Test func contextIgnoresCaseAndPunctuationButNotSentenceEnds() throws {
        let model = try #require(decoder.bigrams)
        for same in ["Thank", "THANK", "thank,", "\u{201C}thank", " thank "] {
            #expect(model.context(previousWord: same) != nil, "\(same)")
        }
        for none in [nil, "", "thank.", "thank!", "thank?", "thank\u{2026}", "thank.\"", "zzzzq", "42"] as [String?] {
            #expect(model.context(previousWord: none) == nil, "\(none ?? "nil")")
        }
        // The source has no apostrophes, so "it's" borrows the counts of "its" and "don't" has none.
        #expect(model.context(previousWord: "it\u{2019}s") != nil)
        #expect(model.context(previousWord: "don't") == nil)
    }

    @Test func tableForAnotherWordListIsRefused() throws {
        let url = try #require(Bundle.module.url(forResource: "bigrams", withExtension: "bin"))
        let data = try Data(contentsOf: url)
        #expect(BigramModel(data: data, words: decoder.words) != nil)
        #expect(BigramModel(data: data, words: Array(decoder.words.dropLast())) == nil)
        #expect(BigramModel(data: data.prefix(100), words: decoder.words) == nil)
    }
}
