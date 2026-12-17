import CoreGraphics
import Testing
@testable import KeyboardCore

/// Autocorrect with the word list that ships, weighted the way the keyboard does it.
struct BundledAutocorrectTests {
    private static let corrector: Autocorrector = {
        let decoder = try! TemplateSwipeDecoder.bundled()
        return Autocorrector(words: zip(decoder.words, decoder.logCounts).map { (word: $0, logCount: Double($1)) },
                             neverSuggest: decoder.neverSuggest)
    }()
    private static let neighbors: [Character: Set<Character>] = {
        let keys = KeyboardGeometry(layout: .letters, size: CGSize(width: 430, height: 320), spacing: 4).letterCenters
        return keys.mapValues { center in
            Set(keys.filter { $0.value != center && hypot(($0.value.x - center.x) / 43, ($0.value.y - center.y) / 80) < 1.3 }.keys)
        }
    }()
    private func fix(_ word: String) -> String? { Self.corrector.correction(for: word, neighbors: Self.neighbors) }

    @Test func fixesCommonTypos() {
        let typos = ["teh": "the", "adn": "and", "recieve": "receive", "becuase": "because", "thier": "their",
                     "freind": "friend", "dont": "don't", "cant": "can't", "im": "I'm", "wierd": "weird",
                     "definately": "definitely", "beleive": "believe", "i": "I", "iphone": "iPhone",
                     "helllo": "hello", "peopel": "people", "goign": "going", "thnaks": "thanks"]
        let wrong = typos.filter { fix($0.key) != $0.value }.map { "\($0.key) gave \(fix($0.key) ?? "no change")" }
        #expect(wrong.isEmpty, "\(wrong.sorted())")
    }

    @Test func leavesRealWordsAlone() {
        for word in ["hello", "keyboard", "accessibility", "emoji", "swipe", "okay", "yeah", "lol", "email",
                     "wifi", "well", "were", "its", "id", "hell", "shell", "ill", "wed", "fuck", "shit", "damn"] {
            let result = fix(word)
            #expect(result == nil, "\(word) became \(result ?? "")")
        }
    }

    @Test func isQuick() {
        let time = ContinuousClock().measure { for _ in 0..<20 { _ = fix("accessibilitt") } }
        #expect(time < .milliseconds(1000), "20 corrections took \(time)")
        print("20 corrections took \(time)")
    }
}
