import Testing
@testable import KeyboardCore

struct AutocorrectTests {
    let corrector = Autocorrector(words: [
        ("the", 23), ("they", 20), ("then", 19), ("hello", 15), ("help", 17), ("world", 18),
        ("receive", 16), ("don't", 18), ("won't", 16), ("wont", 10), ("I", 22), ("I'm", 18), ("a", 22), ("is", 22),
        ("cat", 15), ("car", 17), ("cut", 16), ("zoo", 12), ("keyboard", 14), ("well", 18), ("we'll", 16),
    ])
    let neighbors: [Character: Set<Character>] = [
        "r": ["e", "t", "d", "f"], "t": ["r", "y", "f", "g"], "o": ["i", "p", "k", "l"],
        "p": ["o", "l"], "a": ["q", "w", "s", "z"], "s": ["a", "d", "w", "e", "z", "x"],
        "g": ["f", "h", "t", "y", "v", "b"], "h": ["g", "j", "y", "u", "b", "n"],
        "e": ["w", "r", "s", "d"], "w": ["q", "e", "a", "s"],
    ]
    private func fix(_ word: String) -> String? { corrector.correction(for: word, neighbors: neighbors) }

    @Test func fixesSingleMistakes() {
        #expect(fix("teh") == "the")
        #expect(fix("helo") == "hello" || fix("helo") == "help")
        #expect(fix("helllo") == "hello")
        #expect(fix("wotld") == "world")
        #expect(fix("recieve") == "receive")
        #expect(fix("keybpard") == "keyboard")
    }

    @Test func addsApostrophes() {
        #expect(fix("dont") == "don't")
        #expect(fix("im") == "I'm")
        #expect(fix("wont") == nil)
        #expect(fix("well") == nil)
    }

    @Test func prefersNeighboringKeys() {
        // "cst" is one change from cat and cut. Only a is next to s.
        #expect(fix("cst") == "cat")
    }

    @Test func keepsCapitals() {
        #expect(fix("Teh") == "The")
        #expect(fix("TEH") == "THE")
        #expect(fix("Dont") == "Don't")
        #expect(fix("i") == "I")
        #expect(fix("IM") == "I'M")
    }

    @Test func leavesTheRestAlone() {
        for word in ["", "the", "The", "THE", "I'm", "i'm", "x", "zz", "qwrtp", "abc123", "te-h", "iPhone",
                     "caf\u{E9}", "don\u{2019}t", "hello world"] where word != "i'm" {
            #expect(fix(word) == nil, "\(word)")
        }
        #expect(fix("i'm") == "I'm")
    }

    @Test func neverCorrectsToBlockedWords() {
        let words: [(word: String, logCount: Double)] = [("shit", 16), ("shirt", 14)]
        let unfiltered = Autocorrector(words: words)
        let filtered = Autocorrector(words: words, neverSuggest: ["shit"])
        #expect(unfiltered.correction(for: "shitt", neighbors: neighbors) == "shit")
        #expect(filtered.correction(for: "shitt", neighbors: neighbors) == "shirt")
        // Typed in full, it is a known word and stays as typed.
        #expect(filtered.correction(for: "shit", neighbors: neighbors) == nil)
    }
}
