import CoreGraphics
import Foundation
import Testing
@testable import KeyboardCore

private func settingsData(_ edit: (inout [String: Any]) -> Void) throws -> Data {
    var root = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as! [String: Any]
    edit(&root)
    return try JSONSerialization.data(withJSONObject: root)
}

private func typingEdit(_ root: inout [String: Any], _ edit: (inout [String: Any]) -> Void) {
    var typing = root["typing"] as! [String: Any]
    edit(&typing)
    root["typing"] = typing
}

@Suite struct CustomLayoutTests {
    @Test func defaultsAreCopiesOfTheStandardPagesAndAreValid() {
        let custom = CustomLayouts()
        #expect(custom.letters == KeyboardLayout.letters.rows)
        #expect(custom.numbers == KeyboardLayout.numbers.rows)
        #expect(custom.symbols == KeyboardLayout.symbols.rows)
        for page in LayoutRules.pages { #expect(custom.issues(for: page).isEmpty, "\(page)") }
        #expect(LetterArrangement.custom.rawValue == "custom")
    }

    @Test func builtInKeysMatchTheStandardLayouts() {
        let standard = Dictionary(
            (KeyboardLayout.letters.rows + KeyboardLayout.numbers.rows + KeyboardLayout.symbols.rows).joined()
                .map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for builtIn in BuiltInKey.allCases where builtIn != .savedText {
            #expect(standard[builtIn.key.id]?.action == builtIn.key.action, "\(builtIn)")
            #expect(standard[builtIn.key.id]?.label == builtIn.key.label, "\(builtIn)")
        }
        #expect(BuiltInKey.savedText.key.action == .page(.savedText))
    }

    @Test func layoutForPageUsesCustomPagesOnlyForTheCustomArrangement() {
        var custom = CustomLayouts()
        LayoutEditing.moveKey(in: &custom.letters, fromRow: 0, fromIndex: 0, toRow: 1, toIndex: 0)
        let chosen = KeyboardLayout.layout(for: .letters, arrangement: .custom, custom: custom)
        #expect(chosen?.rows[1].first?.id == "q")
        #expect(KeyboardLayout.layout(for: .letters, arrangement: .qwerty, custom: custom) == .letters)
        #expect(KeyboardLayout.layout(for: .letters, arrangement: .wide, custom: custom) == .wideLetters)
        #expect(KeyboardLayout.layout(for: .tools, arrangement: .custom, custom: custom) == nil)
        // Numbers are used whole, whatever the height.
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 10, arrangement: .custom, custom: custom).rows.count == 5)
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 10, arrangement: .qwerty, custom: custom) == .numbersCompact)
    }

    // MARK: Rules and repair

    @Test func repairRestoresEveryRequiredKey() {
        // Only the letters, nothing else.
        let bare = [KeyboardLayout.letters.rows[0]]
        let issues = LayoutRules.issues(for: bare, page: .letters)
        #expect(issues.count == 6)
        let fixed = LayoutRules.repair(bare, page: .letters)
        let actions = fixed.flatMap { $0.map(\.action) }
        for needed: KeyAction in [.backspace, .nextKeyboard, .page(.numbers), .space, .returnKey, .page(.tools)] {
            #expect(actions.contains(needed), "\(needed)")
        }
        #expect(LayoutRules.isValid(fixed, page: .letters))
        #expect(fixed[0] == bare[0] || fixed[0].starts(with: bare[0]))
    }

    @Test func numbersAndSymbolsKeepABackToLettersKey() {
        for page in [KeyboardPage.numbers, .symbols] {
            var rows = LayoutRules.standardRows(for: page)
            rows = rows.map { $0.filter { $0.action != .page(.letters) } }
            #expect(!LayoutRules.isValid(rows, page: page))
            let fixed = LayoutRules.repair(rows, page: page)
            #expect(fixed.flatMap { $0.map(\.action) }.contains(.page(.letters)))
            #expect(LayoutRules.isValid(fixed, page: page))
        }
    }

    @Test func lettersPageMustKeepAWayToNumbers() {
        var rows = KeyboardLayout.letters.rows.map { $0.filter { $0.action != .page(.numbers) } }
        #expect(LayoutRules.issues(for: rows, page: .letters).contains { $0.message.contains("123") })
        rows = LayoutRules.repair(rows, page: .letters)
        #expect(rows.flatMap { $0.map(\.action) }.contains(.page(.numbers)))
    }

    @Test func globeAndDeleteComeBackWhenRemoved() {
        for page in LayoutRules.pages {
            let rows = LayoutRules.standardRows(for: page).map {
                $0.filter { $0.action != .nextKeyboard && $0.action != .backspace }
            }
            let fixed = LayoutRules.repair(rows, page: page)
            let actions = fixed.flatMap { $0.map(\.action) }
            #expect(actions.contains(.nextKeyboard) && actions.contains(.backspace), "\(page)")
        }
    }

    @Test func emptyRowsAreRemovedAndAnEmptyPageGetsTheStandardRows() {
        var rows = KeyboardLayout.symbols.rows
        rows.insert([], at: 1)
        #expect(LayoutRules.issues(for: rows, page: .symbols).count == 1)
        #expect(LayoutRules.repair(rows, page: .symbols) == KeyboardLayout.symbols.rows)
        #expect(LayoutRules.repair([], page: .letters) == KeyboardLayout.letters.rows)
        #expect(LayoutRules.repair([[], []], page: .numbers) == KeyboardLayout.numbers.rows)
    }

    @Test func widthsStayBetweenHalfAndTen() {
        var rows = KeyboardLayout.letters.rows
        rows[0][0] = rows[0][0].changing(width: 0.1)
        rows[0][1] = rows[0][1].changing(width: 99)
        rows[0][2] = rows[0][2].changing(width: .nan)
        #expect(LayoutRules.issues(for: rows, page: .letters).count == 3)
        let fixed = LayoutRules.repair(rows, page: .letters)
        #expect(fixed[0][0].width == 0.5 && fixed[0][1].width == 10 && fixed[0][2].width == 1)
        #expect(LayoutRules.isValid(fixed, page: .letters))
    }

    @Test func characterTextIsOneToFourCharacters() {
        #expect(LayoutRules.characterKey(id: "x", text: "") == nil)
        #expect(LayoutRules.characterKey(id: "x", text: "  ") == nil)
        #expect(LayoutRules.characterKey(id: "x", text: "abcde") == nil)
        #expect(LayoutRules.characterKey(id: "x", text: ".com")?.label == ".com")
        #expect(LayoutRules.characterKey(id: "x", text: "👍🏽")?.action == .character("👍🏽"))
        var rows = KeyboardLayout.letters.rows
        rows[0].append(Key(id: "long", label: "", spokenName: "", action: .character("abcdefg"), category: .consonant))
        rows[0].append(Key(id: "none", label: "x", spokenName: "x", action: .character(""), category: .consonant))
        let fixed = LayoutRules.repair(rows, page: .letters)
        #expect(fixed[0].last?.action == .character("abcd"))
        #expect(fixed[0].last?.label == "abcd")
        #expect(!fixed[0].contains { $0.id == "none" })
    }

    @Test func autoCategories() {
        #expect(LayoutRules.autoCategory(for: "a") == .vowel)
        #expect(LayoutRules.autoCategory(for: "E") == .vowel)
        #expect(LayoutRules.autoCategory(for: "z") == .consonant)
        #expect(LayoutRules.autoCategory(for: "7") == .number)
        #expect(LayoutRules.autoCategory(for: "?") == .punctuation)
        #expect(LayoutRules.autoCategory(for: ".com") == .punctuation)
    }

    @Test func repairNeverLeavesProblemsEvenForNastyInput() {
        let nasty: [[Key]] = [
            [], [Key(id: "", label: "", spokenName: "", action: .shift, category: .action, width: -3)],
            [Key(id: "a", label: "a", spokenName: "a", action: .character("a"), category: .vowel, width: 1),
             Key(id: "a", label: "a", spokenName: "a", action: .character("a"), category: .vowel, width: .infinity)],
        ]
        for page in LayoutRules.pages {
            let fixed = LayoutRules.repair(nasty, page: page)
            #expect(LayoutRules.isValid(fixed, page: page), "\(page) \(LayoutRules.issues(for: fixed, page: page))")
            let ids = fixed.flatMap { $0.map(\.id) }
            #expect(Set(ids).count == ids.count)
            #expect(LayoutRules.repair(fixed, page: page) == fixed)
        }
    }

    // MARK: Adding keys and ids

    @Test func singleCharacterKeysUseTheCharacterAsIdUntilItIsTaken() {
        var rows = KeyboardLayout.letters.rows
        let comma = LayoutEditing.addKey(.character(text: ",", spokenName: nil), to: &rows, page: .letters, row: 2)
        #expect(comma?.id == ",")
        #expect(comma?.spokenName == "comma")
        #expect(comma?.category == .punctuation)
        let second = LayoutEditing.addKey(.character(text: ",", spokenName: "pause"), to: &rows, page: .letters, row: 2)
        #expect(second?.id.hasPrefix("custom.") == true)
        #expect(second?.spokenName == "pause")
        // A letter that is already there gets its own id, and so does a digit (the number row uses those).
        let digit = LayoutEditing.addKey(.character(text: "5", spokenName: nil), to: &rows, page: .letters, row: 0)
        #expect(digit?.id.hasPrefix("custom.") == true)
        #expect(LayoutEditing.addKey(.character(text: "", spokenName: nil), to: &rows, page: .letters, row: 0) == nil)
        #expect(LayoutEditing.addKey(.character(text: "a", spokenName: nil), to: &rows, page: .letters, row: 40) == nil)
    }

    @Test func generatedIDsAreUniqueAndKeepStable() {
        var rows = KeyboardLayout.letters.rows
        for _ in 0..<60 {
            LayoutEditing.addKey(.copy(of: rows[0][0]), to: &rows, page: .letters, row: 0)
            LayoutEditing.addKey(.builtIn(.space), to: &rows, page: .letters, row: 3)
            LayoutEditing.addKey(.character(text: "q", spokenName: nil), to: &rows, page: .letters, row: 1)
        }
        let ids = rows.flatMap { $0.map(\.id) }
        #expect(Set(ids).count == ids.count)
        // Saving and loading changes nothing, so ids stay put.
        var custom = CustomLayouts()
        custom.letters = rows
        let data = try! JSONEncoder().encode(custom)
        let back = try! JSONDecoder().decode(CustomLayouts.self, from: data)
        #expect(back.letters.flatMap { $0.map(\.id) } == ids)
        // An injected generator makes ids predictable.
        var small = [[Key]()]
        let id = UUID(uuidString: "ABCDEF12-0000-0000-0000-000000000000")!
        let key = LayoutEditing.addKey(.copy(of: BuiltInKey.shift.key), to: &small, page: .symbols, row: 0, uuid: { id })
        #expect(key?.id == "custom.abcdef12")
    }

    @Test func aBuiltInKeyAddedTwiceTheSecondTimeGetsANewID() {
        var rows = KeyboardLayout.numbers.rows
        let first = LayoutEditing.addKey(.builtIn(.shift), to: &rows, page: .numbers, row: 0)
        let second = LayoutEditing.addKey(.builtIn(.shift), to: &rows, page: .numbers, row: 0)
        #expect(first?.id == "shift")
        #expect(second?.id != "shift" && second?.action == .shift)
        let saved = LayoutEditing.addKey(.builtIn(.savedText), to: &rows, page: .numbers, row: 0)
        #expect(saved?.action == .page(.savedText))
    }

    @Test func editingMovesKeysAndRowsWithoutCrashing() {
        var rows = KeyboardLayout.letters.rows
        LayoutEditing.moveKey(in: &rows, fromRow: 0, fromIndex: 0, toRow: 1, toIndex: 99)
        #expect(rows[0].first?.id == "w" && rows[1].last?.id == "q")
        LayoutEditing.moveKeys(in: &rows, row: 0, fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(rows[0].prefix(3).map(\.id) == ["e", "r", "w"])
        LayoutEditing.moveRow(in: &rows, from: 0, to: 2)
        #expect(rows[2].first?.id == "e")
        LayoutEditing.addRow(to: &rows, at: 0)
        #expect(rows[0].isEmpty && rows.count == 5)
        LayoutEditing.removeRow(from: &rows, at: 0)
        LayoutEditing.removeKey(from: &rows, row: 9, index: 9)
        LayoutEditing.moveRow(in: &rows, from: 9, to: 0)
        LayoutEditing.moveKey(in: &rows, fromRow: 9, fromIndex: 0, toRow: 0, toIndex: 0)
        #expect(rows.count == 4)
    }

    @Test func changingAKeyKeepsItsID() {
        let key = KeyboardLayout.letters.rows[0][0]
        let changed = key.changing(label: "Q!", spokenName: "queue", width: 2)
        #expect(changed.id == "q" && changed.width == 2 && changed.spokenName == "queue")
        let retyped = key.changingText(to: "7", spokenName: nil)
        #expect(retyped?.id == "q" && retyped?.action == .character("7") && retyped?.category == .number)
        #expect(key.changingText(to: "", spokenName: nil) == nil)
    }

    // MARK: Settings

    @Test func oldSettingsWithoutCustomLayoutsStillLoad() throws {
        let data = try settingsData { typingEdit(&$0) { $0.removeValue(forKey: "customLayouts") } }
        let loaded = try KeyboardSettings.decoded(from: data)
        #expect(loaded.typing.customLayouts == CustomLayouts())
        #expect(loaded.typing.arrangement == .qwerty)
        let oldest = try KeyboardSettings.decoded(from: Data(#"{"typing":{"arrangement":"wide"}}"#.utf8))
        #expect(oldest.typing.arrangement == .wide)
        #expect(oldest.typing.customLayouts == CustomLayouts())
    }

    @Test func customLayoutsSurviveSaving() throws {
        var settings = KeyboardSettings()
        settings.typing.arrangement = .custom
        LayoutEditing.moveKey(in: &settings.typing.customLayouts.letters, fromRow: 0, fromIndex: 0, toRow: 0, toIndex: 5)
        LayoutEditing.addKey(.character(text: ".com", spokenName: "dot com"), to: &settings.typing.customLayouts.letters,
                             page: .letters, row: 1)
        let loaded = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
        #expect(loaded == settings)
        #expect(loaded.typing.layout(for: .letters)?.rows[1].last?.spokenName == "dot com")
    }

    @Test func brokenSavedCustomLayoutsAreRepairedWhenLoaded() throws {
        let data = try settingsData { root in
            typingEdit(&root) {
                $0["arrangement"] = "custom"
                $0["customLayouts"] = ["letters": [[String: Any]](), "numbers": "nonsense"] as [String: Any]
            }
        }
        let loaded = try KeyboardSettings.decoded(from: data)
        #expect(loaded.typing.arrangement == .custom)
        #expect(loaded.typing.customLayouts.letters == KeyboardLayout.letters.rows)
        for page in LayoutRules.pages { #expect(loaded.typing.customLayouts.issues(for: page).isEmpty) }
        // A page with a key missing comes back with it.
        var custom = CustomLayouts()
        custom.letters[3].removeAll { $0.action == .returnKey }
        let reloaded = try JSONDecoder().decode(CustomLayouts.self, from: JSONEncoder().encode(custom))
        #expect(reloaded.letters.flatMap { $0.map(\.action) }.contains(.returnKey))
    }

    // MARK: Geometry and swipe

    private func swapped(_ a: String, _ b: String) -> KeyboardLayout {
        var rows = KeyboardLayout.letters.rows
        for r in rows.indices {
            for c in rows[r].indices where rows[r][c].id == a || rows[r][c].id == b {
                rows[r][c] = rows[r][c].id == a ? KeyboardLayout.letters.rows.joined().first { $0.id == b }!
                                                : KeyboardLayout.letters.rows.joined().first { $0.id == a }!
            }
        }
        return KeyboardLayout(page: .letters, rows: rows)
    }

    @Test func geometryPlacesACustomLayoutAndTheOtherPagesStillLineUp() {
        var custom = CustomLayouts()
        LayoutEditing.moveKey(in: &custom.letters, fromRow: 0, fromIndex: 9, toRow: 1, toIndex: 0)
        LayoutEditing.removeKey(from: &custom.letters, row: 1, index: 3)
        LayoutEditing.addRow(to: &custom.letters, at: 3)
        LayoutEditing.addKey(.character(text: ".com", spokenName: nil), to: &custom.letters, page: .letters, row: 3)
        custom.numbers = custom.numbers.dropFirst().map { $0 }
        let letters = KeyboardLayout.layout(for: .letters, arrangement: .custom, custom: custom)!
        let numbers = KeyboardLayout.layout(for: .numbers, arrangement: .custom, custom: custom)!
        let size = CGSize(width: 430, height: 340)
        let lettersGeometry = KeyboardGeometry(layout: letters, size: size, spacing: 6)
        #expect(lettersGeometry.keys.count == letters.rows.flatMap { $0 }.count)
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: -0.5, dy: -0.5)
        #expect(lettersGeometry.keys.allSatisfy { bounds.contains($0.frame) && $0.frame.width > 0 })
        let page = KeyboardGeometry.page(numbers, letters: letters, size: size, spacing: 6)
        #expect(page.keys.count == numbers.rows.flatMap { $0 }.count)
        #expect(page.keys.allSatisfy { bounds.contains($0.frame) && $0.frame.width > 0 })
        // The back key sits where 123 is on the letters page, as the pages line up.
        let toNumbers = lettersGeometry.keys.first { $0.key.action == .page(.numbers) }!.frame
        let back = page.keys.first { $0.key.action == .page(.letters) }!.frame
        #expect(abs(toNumbers.minX - back.minX) < 0.5 && abs(toNumbers.maxY - back.maxY) < 0.5)
    }

    @Test func swipeTemplatesFollowMovedLetters() {
        // e and t trade places, and the top row moves right.
        var custom = CustomLayouts()
        custom.letters = swapped("e", "t").rows
        let layout = KeyboardLayout.layout(for: .letters, arrangement: .custom, custom: custom)!
        let moved = Setup(layout: layout, width: 430, height: 320)
        let normal = Setup(width: 430, height: 320)
        #expect(moved.centers["e"] == normal.centers["t"])
        #expect(moved.centers["t"] == normal.centers["e"])
        for word in ["the", "because", "people", "keyboard", "water"] {
            var rng = SeededGenerator(seed: 7)
            let path = moved.swipe(word, noise: .none, rng: &rng)
            let found = decoder.candidates(for: path, letterCenters: moved.centers, keyWidth: moved.keyWidth, limit: 3)
            #expect(found.contains { $0.word == word }, "\(word) \(found.map(\.word))")
            // The old positions no longer decode the word. One wrong letter in "keyboard" is forgiven.
            if word == "keyboard" { continue }
            let old = decoder.candidates(for: path, letterCenters: normal.centers, keyWidth: normal.keyWidth, limit: 1)
            #expect(old.first?.word != word, "\(word) on the old positions")
        }
    }

    @Test func missingLettersJustStopWordsThatNeedThemFromSwiping() {
        var custom = CustomLayouts()
        for r in custom.letters.indices { custom.letters[r].removeAll { $0.id == "z" || $0.id == "q" } }
        let layout = KeyboardLayout.layout(for: .letters, arrangement: .custom, custom: custom)!
        let setup = Setup(layout: layout, width: 430, height: 320)
        #expect(setup.centers["z"] == nil && setup.centers["q"] == nil && setup.centers["e"] != nil)
        var rng = SeededGenerator(seed: 3)
        let path = setup.swipe("people", noise: .none, rng: &rng)
        let found = decoder.candidates(for: path, letterCenters: setup.centers, keyWidth: setup.keyWidth, limit: 4)
        #expect(found.contains { $0.word == "people" })
        #expect(!found.contains { $0.word.contains("z") || $0.word.contains("q") })
    }
}
