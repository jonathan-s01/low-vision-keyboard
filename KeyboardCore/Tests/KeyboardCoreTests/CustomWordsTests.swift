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
        #expect(result == (1, 1, true))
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

    @Test func removedContactNameIsRememberedAndComesBackOnlyWhenAskedFor() {
        var words = CustomWords()
        words.setChosenNames(["Ann", "Bo"], leftOut: [])
        words.remove("Ann")
        #expect(words.names == ["Bo"])
        #expect(words.excluded == ["ann"])
        // The next import leaves it unticked.
        words.setChosenNames(["Ann", "Bo"], leftOut: Set(words.excluded))
        #expect(words.names == ["Bo"])
        // Adding it by hand, or ticking it, clears it.
        words.add("Ann")
        #expect(words.excluded.isEmpty)
        words.remove("Bo")
        words.setChosenNames(["Bo"], leftOut: [])
        #expect(words.excluded.isEmpty)
    }

    @Test func replacingAContactNameRemembersTheOldSpelling() {
        var words = CustomWords()
        words.setChosenNames(["Jon"], leftOut: [])
        let changed = words.replace("Jon", with: "John")
        #expect(changed)
        #expect(words.names == ["John"])
        #expect(words.excluded == ["jon"])
        let recased = words.replace("John", with: "JOHN")
        #expect(recased)
        #expect(words.names == ["JOHN"])
        #expect(words.excluded == ["jon"])
    }

    @Test func removingFromOneListLeavesTheOther() {
        var words = CustomWords()
        words.add("Mara")
        words.setChosenNames(["Mara"], leftOut: [])
        words.remove("Mara", from: .name)
        #expect(words.added == ["Mara"])
        #expect(words.names.isEmpty)
        words.setChosenNames(["Mara"], leftOut: [])
        words.remove("Mara", from: .added)
        #expect(words.added.isEmpty)
        #expect(words.names == ["Mara"])
        let renamed = words.replace("Mara", with: "Marah", in: .name)
        #expect(renamed)
        #expect(words.names == ["Marah"])
    }

    @Test func oldFilesLoadAndOnlyRealListsAreImported() throws {
        let old = try JSONDecoder().decode(CustomWords.self, from: Data(#"{"added":["Zed"]}"#.utf8))
        #expect(old.added == ["Zed"])
        #expect(old.names.isEmpty && old.excluded.isEmpty)
        var words = CustomWords()
        let theme = words.importWords(Data(#"{"name":"A theme","rules":[]}"#.utf8))
        #expect(!theme.recognised && theme.added == 0)
        let array = words.importWords(Data("[1,2]".utf8))
        #expect(!array.recognised)
        let list = words.importWords(Data(#"{"added":["Zed"],"names":["Amy"]}"#.utf8))
        #expect(list.recognised && list.added == 2)
    }

    @Test func listsFromOutsideAreCleanedAndCapped() {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        var many: [String] = []
        for n in 0..<6000 {
            let tail: [Character] = [letters[n / 676 % 26], letters[n / 26 % 26], letters[n % 26]]
            many.append("wx" + String(tail))
        }
        let addedList: [String] = ["Good", "good", "bad1", "x"] + many
        let words = CustomWords(added: addedList, names: ["Amy", "amy", "Bo"], excluded: ["ZED", "q"])
        #expect(words.added.count == CustomWords.maxWords)
        #expect(!words.added.contains("bad1"))
        #expect(words.names == ["Amy", "Bo"])
        #expect(words.excluded == ["zed"])
    }

    @Test func fileIsKeptWhileOnlyLeftOutNamesRemain() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CustomWordsStore(fileURL: url)
        var words = CustomWords()
        words.setChosenNames(["Ann"], leftOut: [])
        words.remove("Ann")
        try store.save(words)
        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(store.load().excluded == ["ann"])
        words.removeAll()
        try store.save(words)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func storeTellsDamagedFromMissingAndKeepsACopy() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("my-words.json")
        let store = CustomWordsStore(fileURL: url)
        guard case .missing = store.read() else { Issue.record("expected missing"); return }
        try Data("not json".utf8).write(to: url)
        guard case .damaged = store.read() else { Issue.record("expected damaged"); return }
        let copy = try #require(store.keepCopyOfDamagedFile())
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(copy).path))
        #expect(store.load().isEmpty)
        // A file that exists but can't be opened is not damaged.
        try Data(#"{"added":["Zed"]}"#.utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path) }
        guard case .unavailable = store.read() else { Issue.record("expected unavailable"); return }
    }

    @Test func customPagesStayWithinTheEditorsLimits() {
        var rows = KeyboardLayout.letters.rows
        for _ in 0..<20 { LayoutEditing.addRow(to: &rows) }
        #expect(rows.count == LayoutRules.maxRows)
        var row = 0
        for _ in 0..<40 { LayoutEditing.addKey(.character(text: "a", spokenName: nil), to: &rows, page: .letters, row: row) }
        #expect(rows[row].count == LayoutRules.maxKeysPerRow)
        row = 1
        var huge: [Key] = []
        for n in 0..<30 { huge.append(Key(id: "k\(n)", label: "a", spokenName: "a", action: .character("a"), category: .consonant, width: 1)) }
        let repaired = LayoutRules.repair(Array(repeating: huge, count: 30), page: .letters)
        #expect(repaired.count <= LayoutRules.maxRows)
        #expect(repaired.allSatisfy { $0.count <= LayoutRules.maxKeysPerRow })
    }
}
