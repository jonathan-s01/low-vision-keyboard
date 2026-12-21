import Foundation
import Testing
@testable import KeyboardCore

struct CustomWordsTests {
    @Test func addsValidWordsOnly() {
        var words = CustomWords()
        let good = [words.add("Zorblat"), words.add("o’neil")]
        let bad = [words.add("a"), words.add("two words"), words.add("abc1"), words.add("")]
        #expect(good == [true, true])
        #expect(bad == [false, false, false, false])
        #expect(words.added == ["Zorblat", "o'neil"])
        let again = words.add("ZorBlat")
        #expect(again)
        #expect(words.added == ["ZorBlat", "o'neil"])
    }

    @Test func splitsNamesAndReplacesEarlierOnes() {
        var words = CustomWords()
        words.setNames(from: ["Old Name"])
        words.setNames(from: ["Mary-Jane", "VAN DYKE", "zoë", "Flat 4b", "", "Mary"])
        #expect(words.names == ["Dyke", "Flat", "Jane", "Mary", "Van", "Zoë"])
        words.remove("flat")
        words.removeNames()
        #expect(words.isEmpty)
    }

    @Test func handAddedWinsOverContactName() {
        var words = CustomWords()
        words.setNames(from: ["Mcgee"])
        words.add("McGee")
        #expect(words.all == ["McGee"])
    }

    @Test func editsChoosesAndImports() {
        var words = CustomWords()
        words.setChosenNames(CustomWords.nameWords(from: ["Zed Quill"]), leftOut: ["quill"])
        #expect(words.names == ["Zed"])
        #expect(words.excluded == ["quill"])
        let renamed = words.replace("Zed", with: "Zedd")
        #expect(renamed)
        #expect(words.names == ["Zedd"])
        let result = words.importWords(Data("Zorblat\nzedd\nbad1\n".utf8))
        #expect(result == (1, 1))
        #expect(words.added == ["Zorblat"])
    }

    @Test func rareDictionaryWordTakesThePersonsCapitals() throws {
        let plain = try TemplateSwipeDecoder.bundled()
        let index = try #require(plain.words.indices.last { plain.words[$0].allSatisfy(\.isLowercase) })
        let rare = plain.words[index]
        let named = rare.prefix(1).uppercased() + rare.dropFirst()
        let decoder = try TemplateSwipeDecoder.bundled(extraWords: [named, "The"])
        #expect(decoder.words.count == plain.words.count)
        #expect(decoder.words.contains(named))
        #expect(!decoder.words.contains("The"))
    }

    @Test func storeRoundTripsAndDeletesWhenEmpty() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CustomWordsStore(fileURL: url)
        var words = CustomWords()
        words.add("Zorblat")
        try store.save(words)
        #expect(store.load() == words)
        try store.save(CustomWords())
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func decoderAndCorrectorKnowTheWords() throws {
        let decoder = try TemplateSwipeDecoder.bundled(extraWords: ["Zorblatt", "Zoë\u{71}ux", "Will"])
        #expect(decoder.words.contains("Zorblatt"))
        #expect(decoder.words.contains("Zoëqux"))
        #expect(!decoder.words.contains("Will"))
        let corrector = Autocorrector(words: zip(decoder.words, decoder.logCounts).map { ($0, Double($1)) })
        #expect(corrector.correction(for: "zorblatt", neighbors: [:]) == "Zorblatt")
        #expect(corrector.correction(for: "Zorblat", neighbors: [:]) == "Zorblatt")
        #expect(corrector.correction(for: "will", neighbors: [:]) == nil)
    }

    @Test func swipingFindsAnAddedName() throws {
        let decoder = try TemplateSwipeDecoder.bundled(extraWords: ["Zorvex"])
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        var centers: [Character: CGPoint] = [:]
        for (row, letters) in rows.enumerated() {
            for (column, letter) in letters.enumerated() {
                centers[letter] = CGPoint(x: Double(column) * 40 + Double(row) * 20 + 20, y: Double(row) * 60 + 30)
            }
        }
        var path: [CGPoint] = []
        let points = "zorvex".map { centers[$0]! }
        for (a, b) in zip(points, points.dropFirst()) {
            for step in 0..<12 {
                let t = Double(step) / 12
                path.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        path.append(points[points.count - 1])
        let found = decoder.candidates(for: path, letterCenters: centers, keyWidth: 40, limit: 3)
        #expect(found.first?.word == "Zorvex")
    }
}
