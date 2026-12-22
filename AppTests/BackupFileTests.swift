import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class BackupFileTests: XCTestCase {
    func sample() -> KeyboardSettings {
        var settings = KeyboardSettings()
        settings.typing.swipeTrailWidth = 12
        settings.savedText = [SavedText(name: "Email", text: "a@example.com", emoji: "📧")]
        settings.darkThemeID = Theme.starters[1].id
        return settings
    }

    func testRoundTripKeepsEverything() throws {
        let original = sample()
        let result = try BackupFile.restore(from: BackupFile.export(original))
        XCTAssertEqual(result.settings, original)
        XCTAssertTrue(result.notes.isEmpty)
    }

    func testSuggestionSettingsAreClampedOnRestore() throws {
        var settings = KeyboardSettings()
        settings.suggestions.enabled = true
        settings.suggestions.count = 7
        settings.suggestions.textSize = 900
        let result = try BackupFile.restore(from: BackupFile.export(settings))
        XCTAssertTrue(result.settings.suggestions.enabled)
        XCTAssertEqual(result.settings.suggestions.count, 3)
        XCTAssertEqual(result.settings.suggestions.textSize, 48)
    }

    func testRejectsBadFiles() {
        for text in ["", "nope", "[]", "{}", #"{"format":"x","version":1,"settings":{}}"#,
                     #"{"format":"accessible-keyboard-backup","version":1}"#] {
            XCTAssertThrowsError(try BackupFile.restore(from: Data(text.utf8)), text) {
                XCTAssertEqual($0 as? BackupFile.Failure, .notABackup)
            }
        }
    }

    func testRejectsLargeFile() {
        XCTAssertThrowsError(try BackupFile.restore(from: Data(count: BackupFile.maxBytes + 1))) {
            XCTAssertEqual($0 as? BackupFile.Failure, .tooLarge)
        }
    }

    func testMissingSettingsGetStandardValues() throws {
        let text = #"{"format":"accessible-keyboard-backup","version":1,"settings":{"typing":{"keySpacing":3}}}"#
        let result = try BackupFile.restore(from: Data(text.utf8))
        XCTAssertEqual(result.settings.themes.count, Theme.starters.count)
        // A backup from before spacing moved into themes gives every theme the person's old value.
        XCTAssertTrue(result.settings.themes.allSatisfy { $0.keySpacing == 3 })
    }

    func testOlderBackupCopiesSpacingAndBubbleSizeIntoItsThemes() throws {
        var themes = [Theme.starters[0], Theme.starters[1]]
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings(themes: themes))) as! [String: Any]
        var encoded = json["themes"] as! [[String: Any]]
        for index in encoded.indices { encoded[index]["keySpacing"] = nil; encoded[index]["bubbleSize"] = nil }
        json["themes"] = encoded
        json["typing"] = ["keySpacing": 8.0, "keyPopupSize": "large"]
        let backup: [String: Any] = ["format": "accessible-keyboard-backup", "version": 1, "settings": json]
        let result = try BackupFile.restore(from: JSONSerialization.data(withJSONObject: backup))
        XCTAssertEqual(result.settings.themes.count, 2)
        XCTAssertTrue(result.settings.themes.allSatisfy { $0.keySpacing == 8 && $0.bubbleSize == .large })
        themes[0].keySpacing = 1
        XCTAssertEqual(themes[0].keySpacing, 1)
    }

    func testClampsNumbers() {
        var settings = sample()
        settings.typing.swipeTrailWidth = 500
        settings.typing.restDelay = -1
        settings.typing.heightFraction = 3
        settings.themes[0].keySpacing = 99
        settings.typing.deleteFastDelay = 0
        settings.typing.emojiSize = 1
        settings.typing.deleteRepeatDelay = 99
        settings.typing.deleteRepeatInterval = 0
        settings.speech.rate = 7
        settings.speech.volume = -2
        let result = BackupFile.sanitized(settings).settings
        XCTAssertEqual(result.typing.swipeTrailWidth, 20)
        XCTAssertEqual(result.typing.restDelay, 0.1)
        XCTAssertEqual(result.typing.heightFraction, 0.5)
        XCTAssertEqual(result.themes[0].keySpacing, 12)
        XCTAssertEqual(result.typing.deleteFastDelay, 1)
        XCTAssertEqual(result.typing.emojiSize, 24)
        XCTAssertEqual(result.typing.deleteRepeatDelay, 1.5)
        XCTAssertEqual(result.typing.deleteRepeatInterval, 0.03)
        XCTAssertEqual(BackupFile.sanitized(TypingSettings()).speakLastWordDelay, 0.25)
        var slow = TypingSettings()
        slow.speakLastWordDelay = 99
        XCTAssertEqual(BackupFile.sanitized(slow).speakLastWordDelay, 1)
        XCTAssertEqual(BackupFile.sanitized(TypingSettings()).savedTextHoldDelay, 0.4)
        var holdy = TypingSettings()
        holdy.savedTextHoldDelay = 99
        XCTAssertEqual(BackupFile.sanitized(holdy).savedTextHoldDelay, 1.5)
        holdy.savedTextHoldDelay = -1
        XCTAssertEqual(BackupFile.sanitized(holdy).savedTextHoldDelay, 0.2)
        XCTAssertEqual(result.speech.rate, 1)
        XCTAssertEqual(result.speech.volume, 0)
    }

    func testAlwaysSpeakKeysAreCleanedOnRestore() {
        var speech = SpeechSettings()
        speech.setAlwaysSpeaking(.numbers, true)
        speech.setAlwaysSpeaking(.delete, true)
        speech.alwaysSpeakExtraKeys = "@q"
        let kept = BackupFile.sanitized(speech)
        XCTAssertEqual(kept.alwaysSpeak, speech.alwaysSpeak)
        // Only categories and key ids can be chosen. Unknown ids and other selectors are dropped.
        speech.alwaysSpeak = [.all, .row(1), .keys(["zzz", "@"]), .keys(["zzz"]), .category(.space), .category(.space)]
        let cleaned = BackupFile.sanitized(speech)
        XCTAssertEqual(cleaned.alwaysSpeak, [.keys(["@"]), .category(.space)])
        speech.alwaysSpeak = Array(repeating: KeySelector.category(.number), count: 500)
        XCTAssertEqual(BackupFile.sanitized(speech).alwaysSpeak, [.category(.number)])
    }

    func testClampsListsAndText() {
        var settings = sample()
        settings.themes = (0..<80).map { i in
            var theme = Theme.starters[0]
            theme.id = UUID()
            theme.name = "T\(i)"
            return theme
        }
        settings.activeThemeID = UUID()
        settings.darkThemeID = UUID()
        settings.savedText = (0..<300).map {
            SavedText(name: String(repeating: "n", count: 400), text: String(repeating: "t", count: 20_000),
                      emoji: $0 == 0 ? "not emoji" : "😀")
        }
        settings.favoriteEmoji = FavoriteEmoji(["😀", "a", "ab", "1", "😂"])
        let result = BackupFile.sanitized(settings)
        XCTAssertEqual(result.settings.themes.count, BackupFile.maxThemes)
        XCTAssertEqual(result.settings.activeThemeID, result.settings.themes[0].id)
        XCTAssertNil(result.settings.darkThemeID)
        XCTAssertEqual(result.settings.savedText.count, BackupFile.maxSavedText)
        XCTAssertEqual(result.settings.savedText[0].name.count, BackupFile.maxNameLength)
        XCTAssertEqual(result.settings.savedText[0].text.count, BackupFile.maxSavedTextLength)
        XCTAssertNil(result.settings.savedText[0].emoji)
        XCTAssertEqual(Set(result.settings.savedText.map(\.id)).count, BackupFile.maxSavedText)
        XCTAssertEqual(result.settings.favoriteEmoji.emoji, ["😀", "😂"])
        XCTAssertEqual(result.notes.count, 2)
    }

    func testThemesAreCleanedAndIDsKept() {
        var settings = sample()
        settings.themes[0].base.borderWidth = 100
        let result = BackupFile.sanitized(settings).settings
        XCTAssertEqual(result.themes[0].id, settings.themes[0].id)
        XCTAssertEqual(result.themes[0].base.borderWidth, 8)
    }

    func testDuplicateThemeIDsGetNewOnes() {
        var settings = sample()
        settings.themes = [Theme.starters[0], Theme.starters[0]]
        let ids = BackupFile.sanitized(settings).settings.themes.map(\.id)
        XCTAssertEqual(Set(ids).count, 2)
    }

    func testApplyRestoreDoesNotNeedUIAndFileNameIsDated() {
        XCTAssertTrue(BackupFile.fileName(on: Date(timeIntervalSince1970: 0)).hasSuffix(".json"))
    }
}

final class BackupListsTests: XCTestCase {
    private func temporaryStores() -> (CustomWordsStore, PersonalCorrectionsStore, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (CustomWordsStore(fileURL: folder.appendingPathComponent("my-words.json")),
                PersonalCorrectionsStore(fileURL: folder.appendingPathComponent("personal-corrections.json")), folder)
    }

    private func lists() -> (CustomWords, PersonalCorrections) {
        var words = CustomWords()
        words.add("Zorblat")
        words.setChosenNames(["Amy", "Bo"], leftOut: ["bo"])
        var fixes = PersonalCorrections()
        fixes.add(.init(typo: "teh", intended: "the"))
        return (words, fixes)
    }

    func testRoundTripKeepsTheLists() throws {
        let (words, fixes) = lists()
        let result = try BackupFile.restore(from: BackupFile.export(KeyboardSettings(), myWords: words, typoFixes: fixes))
        XCTAssertEqual(result.myWords, words)
        XCTAssertEqual(result.typoFixes, fixes)
        XCTAssertTrue(result.notes.isEmpty)
        XCTAssertTrue(BackupFile.confirmationText(for: result).contains("Swipe practice is not in a backup"))
    }

    func testOldBackupHasNoLists() throws {
        let result = try BackupFile.restore(from: BackupFile.export(KeyboardSettings()))
        XCTAssertNil(result.myWords)
        XCTAssertNil(result.typoFixes)
        XCTAssertTrue(BackupFile.confirmationText(for: result).contains("yours stay as they are"))
    }

    func testBadEntriesAreDropped() throws {
        let text = #"""
        {"format":"accessible-keyboard-backup","version":1,"settings":{},
         "myWords":{"added":["Good","bad1","x","Good"],"names":["Amy",5],"excluded":["Q"]},
         "typoFixes":{"version":1,"pairs":[{"typo":"teh","intended":"the"},{"typo":"1","intended":"x"},{"typo":"same","intended":"same"}]}}
        """#
        let result = try BackupFile.restore(from: Data(text.utf8))
        XCTAssertEqual(result.myWords?.added, ["Good"])
        XCTAssertEqual(result.myWords?.names, ["Amy"])
        XCTAssertEqual(result.typoFixes?.pairs.map(\.typo), ["teh"])
        XCTAssertFalse(result.notes.isEmpty)
    }

    func testNewerVersionIsSaidPlainly() {
        let text = #"{"format":"accessible-keyboard-backup","version":2,"settings":{}}"#
        XCTAssertThrowsError(try BackupFile.restore(from: Data(text.utf8))) {
            XCTAssertEqual($0 as? BackupFile.Failure, .newerVersion)
            XCTAssertTrue(BackupFile.Failure.newerVersion.message.contains("newer version"))
        }
    }

    func testRestoreReplacesListsAndUndoBringsThemBack() throws {
        let (words, fixes) = lists()
        let (wordStore, fixStore, folder) = temporaryStores()
        defer { try? FileManager.default.removeItem(at: folder) }
        var mine = CustomWords(); mine.add("Mine")
        try wordStore.save(mine)
        let result = BackupFile.RestoreResult(settings: KeyboardSettings(), notes: [], myWords: words, typoFixes: fixes)
        let applied = BackupLists.apply(result, words: wordStore, fixes: fixStore)
        XCTAssertTrue(applied.notes.isEmpty)
        XCTAssertEqual(wordStore.load(), words)
        XCTAssertEqual(fixStore.load(), fixes)
        XCTAssertTrue(BackupLists.undo(applied.previous, words: wordStore, fixes: fixStore).isEmpty)
        XCTAssertEqual(wordStore.load(), mine)
        XCTAssertTrue(fixStore.load().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixStore.fileURL.path))
    }

    func testBackupWithoutListsLeavesThemAlone() throws {
        let (wordStore, fixStore, folder) = temporaryStores()
        defer { try? FileManager.default.removeItem(at: folder) }
        var mine = CustomWords(); mine.add("Mine")
        try wordStore.save(mine)
        let applied = BackupLists.apply(.init(settings: KeyboardSettings(), notes: []), words: wordStore, fixes: fixStore)
        XCTAssertNil(applied.previous.myWords)
        XCTAssertEqual(wordStore.load(), mine)
    }

    func testDamagedListIsNotReplaced() throws {
        let (words, _) = lists()
        let (wordStore, fixStore, folder) = temporaryStores()
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("junk".utf8).write(to: wordStore.fileURL)
        let result = BackupFile.RestoreResult(settings: KeyboardSettings(), notes: [], myWords: words)
        let applied = BackupLists.apply(result, words: wordStore, fixes: fixStore)
        XCTAssertEqual(applied.notes.count, 1)
        XCTAssertEqual(try Data(contentsOf: wordStore.fileURL), Data("junk".utf8))
    }

    func testOpeningADamagedFileKeepsACopyAndNoStoreSaysSo() throws {
        let (wordStore, _, folder) = temporaryStores()
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("junk".utf8).write(to: wordStore.fileURL)
        let opened = ListOpening.words(wordStore)
        XCTAssertTrue(opened.canSave)
        XCTAssertTrue(opened.notice?.contains("A copy was kept") == true)
        XCTAssertFalse(ListOpening.words(nil).canSave)
        XCTAssertTrue(ListOpening.words(nil).notice?.contains("can't be saved") == true)
    }

    func testRestoreCleansEmojiSizesAndLayouts() {
        var typing = TypingSettings()
        typing.emojiSearchSize = 500
        typing.emojiKeyboardHeightFraction = 0.01
        XCTAssertEqual(BackupFile.sanitized(typing).emojiSearchSize, 64)
        XCTAssertEqual(BackupFile.sanitized(typing).emojiKeyboardHeightFraction, 0.25)
        let key = Key(id: "a", label: "a", spokenName: "a", action: .character("a"), category: .consonant, width: 1)
        typing.customLayouts.letters = Array(repeating: Array(repeating: key, count: 40), count: 40)
        let cleaned = BackupFile.sanitized(typing).customLayouts.letters
        XCTAssertLessThanOrEqual(cleaned.count, LayoutRules.maxRows)
        XCTAssertTrue(cleaned.allSatisfy { $0.count <= LayoutRules.maxKeysPerRow })
    }
}
