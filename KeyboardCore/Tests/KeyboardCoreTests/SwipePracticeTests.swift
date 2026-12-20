import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

@Suite struct SwipePracticeTests {
    let setup = Setup(width: 430, height: 320)
    var pitch: Double { setup.keyWidth + 6 }
    var rowHeight: Double { TemplateSwipeDecoder.rowHeight(letterCenters: setup.centers, keyWidth: pitch) }

    /// A practice swipe of every word, landing `bias` away from the keys (in key pitches and row heights).
    func swipes(bias: SwipeOffset, noise: Noise = .mild, seed: UInt64 = 5, words: [String] = SwipePractice.words) -> [PracticeSwipe] {
        var rng = SeededGenerator(seed: seed)
        return words.map { word in
            let path = setup.swipe(word, noise: noise, rng: &rng)
                .map { CGPoint(x: $0.x + bias.x * pitch, y: $0.y + bias.y * rowHeight) }
            let times = path.indices.map { Double($0) * 0.01 }
            return PracticeSwipe(word: word, path: path, times: times, letterCenters: setup.centers, keyPitch: pitch)
        }
    }

    @Test func wordsAreDistinctPathsAndCoverTheKeyboard() {
        let words = SwipePractice.words
        #expect(words.count >= 28 && words.count <= 32)
        var seen = Set<String>()
        for word in words {
            var path = ""
            for c in word where c != path.last { path.append(c) }
            #expect(seen.insert(path).inserted, "\(word) has the same path as another word")
        }
        for pair in ["into", "info", "then", "them", "put", "pit", "or", "our"] { #expect(words.contains(pair)) }
        let letters = Set(words.joined())
        for c in "qwertyuiopasdfghjklzxcvbnm" where !"xz".contains(c) { #expect(letters.contains(c), "\(c) is never swiped") }
        // The top-left and bottom-right areas are used as starts and ends.
        #expect(words.contains { $0.hasPrefix("q") } && words.contains { $0.hasSuffix("m") || $0.hasSuffix("n") })
    }

    @Test func exactSwipesComeOutRight() {
        let result = SwipePractice.analyse(swipes(bias: .zero, noise: .none), decoder: decoder)
        // or/our and pit/put are close on purpose, so a perfect swipe may still be mistaken for the other.
        #expect(result.stillWrong.allSatisfy { ["or", "pit"].contains($0.word) }, "\(result.stillWrong)")
        #expect(result.swipes == SwipePractice.words.count)
        #expect(result.rightWithout >= result.swipes - 2)
        #expect(result.recommended == .zero)
    }

    @Test func aPersonWhoLandsLowAndLeftGetsACorrection() {
        let truth = SwipeOffset(x: -0.25, y: 0.3)
        let result = SwipePractice.analyse(swipes(bias: truth), decoder: decoder)
        #expect(result.enoughSwipes)
        #expect(abs(result.offset.x - truth.x) < 0.12 && abs(result.offset.y - truth.y) < 0.12)
        #expect(result.rightWithCorrection - result.rightWithout >= SwipePractice.minimumGain)
        #expect(result.recommended == result.offset)
        #expect(result.hasUsefulCorrection)
    }

    @Test func aCorrectionThatDoesNotHelpIsNotRecommended() {
        // Landing a little off but not enough to change any word.
        let result = SwipePractice.analyse(swipes(bias: SwipeOffset(x: 0.03, y: 0.03), noise: .none), decoder: decoder)
        #expect(result.recommended == .zero)
        #expect(!result.hasUsefulCorrection)
    }

    @Test func tooFewSwipesSaysNothing() {
        let few = Array(swipes(bias: SwipeOffset(x: 0, y: 0.3)).prefix(SwipePractice.minimumSwipes - 1))
        let result = SwipePractice.analyse(few, decoder: decoder)
        #expect(!result.enoughSwipes)
        #expect(result.recommended == .zero)
    }

    @Test func stillWrongWordsSayWhatCameOut() {
        var all = swipes(bias: .zero, noise: .none)
        // "into" swiped like "info": the path of info, labelled into.
        let info = swipes(bias: .zero, noise: .none, words: ["info"])[0]
        all[0] = PracticeSwipe(word: "into", points: info.points, centers: info.centers, times: info.times)
        let result = SwipePractice.analyse(all, decoder: decoder)
        #expect(result.stillWrong.contains { $0.word == "into" && $0.cameOutAs == "info" })
    }

    @Test func wildSwipesAreLeftOutOfTheOffset() {
        var all = swipes(bias: SwipeOffset(x: 0, y: 0.2), noise: .none)
        for i in 0..<5 {
            // Starts three keys away from the first letter.
            var s = all[i]
            s.points = s.points.map { CGPoint(x: $0.x + 3, y: $0.y) }
            all[i] = s
        }
        let offset = SwipePractice.offset(of: all)
        #expect(abs(offset.x) < 0.05)
        #expect(abs(offset.y - 0.2) < 0.05)
    }

    @Test func offsetIsClampedAndSubtracts() {
        let huge = SwipeOffset(x: 2, y: -2).clamped
        #expect(huge == SwipeOffset(x: 0.4, y: -0.4))
        #expect(SwipeOffset(x: .nan, y: .infinity).clamped == .zero)
        let moved = SwipeOffset(x: 0.5, y: 0.25).subtracted(from: [CGPoint(x: 100, y: 100)], keyWidth: 40, rowHeight: 60)
        #expect(moved == [CGPoint(x: 80, y: 85)])
        let centers = setup.centers
        let viaCentres = SwipeOffset(x: 0.5, y: 0.25).subtracted(from: [CGPoint(x: 100, y: 100)], keyWidth: pitch, letterCenters: centers)
        #expect(viaCentres == [CGPoint(x: 100 - 0.5 * pitch, y: 100 - 0.25 * rowHeight)])
    }

    @Test func practiceSwipesSurviveEncoding() throws {
        let one = swipes(bias: .zero, words: ["into"])
        let back = try JSONDecoder().decode([PracticeSwipe].self, from: JSONEncoder().encode(one))
        #expect(back == one)
    }

    @Test func settingsFilesWithoutAnOffsetStillLoadAndKeepOne() throws {
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as! [String: Any]
        var typing = old["typing"] as! [String: Any]
        typing.removeValue(forKey: "swipeOffset")
        old["typing"] = typing
        let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: old))
        #expect(loaded.typing.swipeOffset == .zero)
        var settings = KeyboardSettings()
        settings.typing.swipeOffset = SwipeOffset(x: 0.1, y: -0.2)
        let back = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
        #expect(back.typing.swipeOffset == SwipeOffset(x: 0.1, y: -0.2))
    }
}
