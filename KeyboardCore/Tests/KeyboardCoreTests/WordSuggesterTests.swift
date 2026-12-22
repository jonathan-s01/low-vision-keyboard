import Foundation
import Testing
@testable import KeyboardCore

@Suite struct WordSuggesterTests {
    static let sample: [(word: String, logCount: Double)] = [
        ("the", 20), ("this", 18), ("that", 19), ("there", 17), ("then", 16), ("thank", 15),
        ("I", 19), ("London", 12), ("iPhone", 11), ("darn", 10), ("dart", 9),
    ]
    let suggester = WordSuggester(words: sample, neverSuggest: ["darn"])

    @Test func completesByFrequency() {
        #expect(suggester.suggestions(partial: "th", previousWord: nil, limit: 3) == ["the", "that", "this"])
        #expect(suggester.suggestions(partial: "th", previousWord: nil, limit: 1) == ["the"])
    }

    @Test func exactKnownWordComesFirstAsTyped() {
        #expect(suggester.suggestions(partial: "then", previousWord: nil, limit: 3) == ["then"])
        #expect(suggester.suggestions(partial: "the", previousWord: nil, limit: 3) == ["the", "there", "then"])
        #expect(suggester.suggestions(partial: "Thi", previousWord: nil, limit: 3) == ["This"])
    }

    @Test func unknownWordGetsOnlyCompletions() {
        #expect(suggester.suggestions(partial: "tha", previousWord: nil, limit: 3) == ["that", "thank"])
        #expect(suggester.suggestions(partial: "zzz", previousWord: nil, limit: 3).isEmpty)
    }

    @Test func blockedWordsAreNeverOffered() {
        #expect(suggester.suggestions(partial: "dar", previousWord: nil, limit: 3) == ["dart"])
        #expect(suggester.suggestions(partial: "darn", previousWord: nil, limit: 3).isEmpty)
    }

    @Test func ownWordsAreOfferedAndBlockedOnesBecomeAllowed() {
        // The decoder removes words the person added from the blocked set before building this.
        let own = WordSuggester(words: Self.sample + [("Zoe", 17), ("darnell", 17)], neverSuggest: [])
        #expect(own.suggestions(partial: "zo", previousWord: nil, limit: 3) == ["Zoe"])
        #expect(own.suggestions(partial: "darn", previousWord: nil, limit: 3).contains("darn"))
    }

    @Test func capitalsFollowWhatWasTyped() {
        #expect(suggester.suggestions(partial: "Tha", previousWord: nil, limit: 2) == ["That", "Thank"])
        #expect(suggester.suggestions(partial: "THA", previousWord: nil, limit: 2) == ["THAT", "THANK"])
        #expect(suggester.suggestions(partial: "lon", previousWord: nil, limit: 1) == ["London"])
        #expect(suggester.suggestions(partial: "iph", previousWord: nil, limit: 1) == ["iPhone"])
        #expect(suggester.suggestions(partial: "Iph", previousWord: nil, limit: 1) == ["iPhone"])
        #expect(WordSuggester.cased("the", capitalizeFirst: true, allCaps: false) == "The")
        #expect(WordSuggester.cased("the", capitalizeFirst: true, allCaps: true) == "THE")
    }

    @Test func limitZeroAndEmptyContext() {
        #expect(suggester.suggestions(partial: "th", previousWord: nil, limit: 0).isEmpty)
        #expect(suggester.suggestions(partial: "", previousWord: nil, limit: 3).isEmpty)
        #expect(suggester.suggestions(partial: "", previousWord: "the", limit: 3).isEmpty)  // no pair data
    }

    // MARK: With the bundled data

    static let decoder: TemplateSwipeDecoder = {
        do { return try TemplateSwipeDecoder.bundled(extraWords: ["Zephyrine"]) } catch { fatalError("\(error)") }
    }()

    @Test func nextWordsFollowThePreviousWord() {
        let real = WordSuggester(decoder: Self.decoder)
        let next = real.suggestions(partial: "", previousWord: "thank", limit: 3)
        #expect(next.first == "you")
        #expect(real.suggestions(partial: "", previousWord: "thank.", limit: 3).isEmpty)  // sentence ended
        #expect(real.suggestions(partial: "", previousWord: "thank", limit: 3, capitalizeFirst: true).first == "You")
    }

    @Test func previousWordChangesTheOrder() {
        let real = WordSuggester(decoder: Self.decoder)
        let plain = real.suggestions(partial: "y", previousWord: nil, limit: 3)
        let after = real.suggestions(partial: "y", previousWord: "thank", limit: 3)
        #expect(after.first == "you")
        #expect(!plain.isEmpty)
    }

    @Test func bundledListKeepsBlockedWordsOut() {
        let real = WordSuggester(decoder: Self.decoder)
        for word in Self.decoder.neverSuggest.prefix(200) where word.count >= 4 {
            let found = real.suggestions(partial: String(word.prefix(word.count)), previousWord: nil, limit: 3)
            #expect(!found.contains { $0.lowercased() == word })
        }
        #expect(real.suggestions(partial: "zephy", previousWord: nil, limit: 3).contains("Zephyrine"))
    }

    @Test func lookupIsFastAndSmall() {
        let started = ContinuousClock.now
        let real = WordSuggester(decoder: Self.decoder)
        let built = ContinuousClock.now - started
        let clock = ContinuousClock()
        let prefixes = ["a", "t", "s", "th", "wh", "co", "pro", "inter", "x", "q"]
        var worst = Duration.zero
        var total = Duration.zero
        var runs = 0
        for round in 0..<20 {
            for prefix in prefixes {
                let time = clock.measure {
                    _ = real.suggestions(partial: prefix, previousWord: round % 2 == 0 ? "of" : nil, limit: 3)
                }
                worst = max(worst, time)
                total += time
                runs += 1
            }
        }
        let average = total / runs
        print("WordSuggester: build \(built), average lookup \(average), worst \(worst), index \(real.approximateMemoryBytes) bytes, words \(real.words.count)")
        #expect(worst < .milliseconds(20))
        #expect(real.approximateMemoryBytes < 4_000_000)
    }
}
