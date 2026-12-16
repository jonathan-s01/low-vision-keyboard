import Foundation
import Testing
@testable import KeyboardCore

@Test func everyKeyIDIsUniqueWithinItsPage() {
    for page in KeyboardPage.allCases {
        guard let layout = KeyboardLayout.layout(for: page) else { continue }
        let ids = layout.rows.flatMap { $0 }.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(layout.rows.count == (page == .numbers ? 5 : 4))
    }
}

private func said(_ utterances: [Utterance]) -> [String] { utterances.map(\.text) }

@Test func speaksEachLetterThenTheWord() {
    var planner = SpeechPlanner()
    #expect(said(planner.inserted("h", contextBefore: "")) == ["h"])
    #expect(said(planner.inserted("i", contextBefore: "h")) == ["i"])
    #expect(said(planner.inserted(" ", contextBefore: "hi")) == ["hi"])
    #expect(said(planner.inserted(" ", contextBefore: "hi ")) == ["space"])
}

@Test func laggingContextDoesNotCutTheSpokenWord() {
    var planner = SpeechPlanner()
    for letter in [" ", "c", "a", "t"] { _ = planner.inserted(letter, contextBefore: "") }
    #expect(said(planner.inserted(" ", contextBefore: " ca")) == ["cat"])
}

@Test func wideLayoutHasEveryLetterOnce() {
    let letters = KeyboardLayout.wideLetters.rows.flatMap { $0 }.map(\.id).filter { $0.count == 1 && $0.first!.isLetter }
    #expect(letters.joined() == "abcdefghijklmnopqrstuvwxyz")
    #expect(KeyboardLayout.layout(for: .letters, arrangement: .wide) == .wideLetters)
    #expect(KeyboardLayout.layout(for: .numbers, arrangement: .wide) == .numbers)
}

@Test func speaksCapitalsLikeVoiceOver() {
    var planner = SpeechPlanner()
    #expect(said(planner.inserted("H", contextBefore: "")) == ["cap H"])
    #expect(planner.deletedBackward(contextBefore: "H") == [Utterance("cap H", pitch: .low)])
}

@Test func speaksWordAndPunctuation() {
    var planner = SpeechPlanner()
    #expect(said(planner.inserted("!", contextBefore: "say don't")) == ["don't", "exclamation mark"])
}

@Test func deletingSpeaksOnlyTheCharacterInALowPitch() {
    var planner = SpeechPlanner()
    #expect(planner.deletedBackward(contextBefore: "say hello") == [Utterance("o", pitch: .low)])
    #expect(planner.deletedBackward(contextBefore: "") == [])
}

@Test func remainingWordIsOptional() {
    var planner = SpeechPlanner()
    planner.settings.speaksRemainingWord = true
    #expect(planner.deletedBackward(contextBefore: "say hello")
        == [Utterance("o", pitch: .low), Utterance("hell")])
    #expect(planner.deletedBackward(contextBefore: "a") == [Utterance("a", pitch: .low)])
}

@Test func swipedWordsAndItemsAreSpokenOnce() {
    var planner = SpeechPlanner()
    #expect(planner.insertedWord("hello") == [Utterance("hello")])
    #expect(planner.deletedWord("hello") == [Utterance("hello", pitch: .low)])
    #expect(planner.typedBuffer.isEmpty)
    #expect(planner.insertedItem("me@example.com", name: "home email") == [Utterance("home email")])
}

@Test func hiddenTextFallsBackToWhatWasTyped() {
    var planner = SpeechPlanner()
    for letter in ["c", "a", "t"] { _ = planner.inserted(letter, contextBefore: nil) }
    #expect(said(planner.deletedBackward(contextBefore: nil)) == ["t"])
    #expect(said(planner.inserted(" ", contextBefore: nil)) == ["ca"])
    planner.reset()
    #expect(planner.deletedBackward(contextBefore: nil) == [])
}

@Test func eachSpeechSettingCanBeTurnedOff() {
    var planner = SpeechPlanner()
    planner.settings.speaksCharacters = false
    planner.settings.speaksDeletedCharacters = false
    planner.settings.speaksInsertedItems = false
    #expect(planner.inserted("a", contextBefore: "") == [])
    #expect(said(planner.inserted(" ", contextBefore: "cat")) == ["cat"])
    #expect(planner.deletedBackward(contextBefore: "cat") == [])
    #expect(planner.insertedItem("😀", name: "grinning face") == [])
    planner.settings.speaksWords = false
    #expect(planner.inserted(" ", contextBefore: "cat") == [])
    #expect(planner.insertedWord("cat") == [])
}

// MARK: Always speak these keys

private func quiet() -> SpeechPlanner {
    var planner = SpeechPlanner()
    planner.settings.speaksCharacters = false
    planner.settings.speaksWords = false
    planner.settings.speaksDeletedCharacters = false
    return planner
}

@Test func nothingIsAlwaysSpokenByDefault() {
    #expect(SpeechSettings().alwaysSpeak.isEmpty)
    var planner = quiet()
    #expect(planner.inserted("7", contextBefore: "") == [])
    #expect(planner.inserted("?", contextBefore: "") == [])
    #expect(planner.deletedBackward(contextBefore: "a") == [])
}

@Test func alwaysSpeakNumbersWorksWithCharacterSpeechOff() {
    var planner = quiet()
    planner.settings.setAlwaysSpeaking(.numbers, true)
    #expect(said(planner.inserted("7", contextBefore: "")) == ["7"])
    #expect(planner.inserted("a", contextBefore: "7") == [])
    #expect(planner.inserted("?", contextBefore: "7a") == [])
}

@Test func alwaysSpeakSymbolsCoversPunctuation() {
    var planner = quiet()
    planner.settings.setAlwaysSpeaking(.symbols, true)
    for (typed, name) in [("?", "question mark"), (".", "period"), ("@", "at"), ("€", "euro"), ("…", "ellipsis")] {
        #expect(said(planner.inserted(typed, contextBefore: "")) == [name])
    }
    #expect(planner.inserted("5", contextBefore: "") == [])
    // Words stay off, so only the symbol is said after a word.
    #expect(said(planner.inserted("!", contextBefore: "hello")) == ["exclamation mark"])
}

@Test func alwaysSpeakSpaceAndReturn() {
    var planner = quiet()
    planner.settings.setAlwaysSpeaking(.space, true)
    #expect(said(planner.inserted(" ", contextBefore: "cat")) == ["space"])
    #expect(planner.inserted("\n", contextBefore: "cat ") == [])
    planner.settings.setAlwaysSpeaking(.returnKey, true)
    #expect(said(planner.inserted("\n", contextBefore: "cat ")) == ["new line"])
    // With words on, finishing a word with space still says only the word, as with characters on.
    var talker = SpeechPlanner()
    talker.settings.speaksCharacters = false
    talker.settings.setAlwaysSpeaking(.space, true)
    for letter in ["c", "a", "t"] { _ = talker.inserted(letter, contextBefore: nil) }
    #expect(said(talker.inserted(" ", contextBefore: nil)) == ["cat"])
}

@Test func alwaysSpeakDeleteSaysWhatWasRemovedInTheLowPitch() {
    var planner = quiet()
    planner.settings.setAlwaysSpeaking(.delete, true)
    #expect(planner.deletedBackward(contextBefore: "cat") == [Utterance("t", pitch: .low)])
    #expect(planner.deletedWord("cat") == [Utterance("cat", pitch: .low)])
    #expect(planner.deletedText("cat ") == [Utterance("cat", pitch: .low)])
    planner.settings.setAlwaysSpeaking(.delete, false)
    #expect(planner.deletedBackward(contextBefore: "cat") == [])
}

@Test func individualKeysCanBeChosen() {
    var planner = quiet()
    planner.settings.alwaysSpeakExtraKeys = "@ Q#x!?"
    // Spaces are dropped, letters are lowercased, and the keys are kept in layout order.
    #expect(planner.settings.alwaysSpeakExtraKeys == "qx#@?!")
    #expect(said(planner.inserted("@", contextBefore: "")) == ["at"])
    #expect(said(planner.inserted("q", contextBefore: "")) == ["q"])
    #expect(said(planner.inserted("Q", contextBefore: "q")) == ["cap Q"])
    #expect(planner.inserted("w", contextBefore: "qQ") == [])
    #expect(planner.inserted("3", contextBefore: "") == [])
    planner.settings.alwaysSpeakExtraKeys = ""
    #expect(planner.inserted("@", contextBefore: "") == [])
    #expect(planner.settings.alwaysSpeak.isEmpty)
}

@Test func groupsAndIndividualKeysDoNotDisturbEachOther() {
    var settings = SpeechSettings()
    settings.setAlwaysSpeaking(.returnKey, true)
    settings.setAlwaysSpeaking(.delete, true)
    settings.alwaysSpeakExtraKeys = "@"
    settings.setAlwaysSpeaking(.numbers, true)
    #expect(settings.isAlwaysSpeaking(.returnKey) && settings.isAlwaysSpeaking(.delete) && settings.isAlwaysSpeaking(.numbers))
    #expect(!settings.isAlwaysSpeaking(.space) && !settings.isAlwaysSpeaking(.symbols))
    #expect(settings.alwaysSpeakExtraKeys == "@")
    settings.alwaysSpeakExtraKeys = "#"
    #expect(settings.isAlwaysSpeaking(.returnKey) && settings.isAlwaysSpeaking(.delete))
    settings.setAlwaysSpeaking(.numbers, false)
    #expect(settings.alwaysSpeakExtraKeys == "#")
    #expect(!settings.isAlwaysSpeaking(.numbers))
}

@Test func exploringAKeyUsesTheSameList() {
    var settings = SpeechSettings()
    settings.setAlwaysSpeaking(.space, true)
    let layout = KeyboardLayout.letters
    let space = layout.rows[3][2]
    let position = layout.position(of: "space")!
    #expect(settings.alwaysSpeaks(space, at: position))
    #expect(!settings.alwaysSpeaks(layout.rows[0][0], at: KeyPosition(row: 0, column: 0)))
}

@Test func settingsFromBeforeAlwaysSpeakStillLoad() throws {
    let settings = KeyboardSettings()
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var speech = json["speech"] as! [String: Any]
    speech["alwaysSpeak"] = nil
    json["speech"] = speech
    var typing = json["typing"] as! [String: Any]
    typing["savedTextHoldDelay"] = nil
    json["typing"] = typing
    let data = try JSONSerialization.data(withJSONObject: json)
    #expect(String(decoding: data, as: UTF8.self).contains("alwaysSpeak") == false)
    let loaded = try KeyboardSettings.decoded(from: data)
    #expect(loaded.speech.alwaysSpeak.isEmpty)
    #expect(loaded.typing.savedTextHoldDelay == 0.4)
    #expect(loaded.speech == settings.speech)
    #expect(loaded.themes == settings.themes)
}

@Test func alwaysSpeakChoicesSurviveSavingAndLoading() throws {
    var settings = KeyboardSettings()
    settings.speech.setAlwaysSpeaking(.numbers, true)
    settings.speech.setAlwaysSpeaking(.delete, true)
    settings.speech.alwaysSpeakExtraKeys = "@#"
    settings.typing.savedTextHoldDelay = 0.7
    let loaded = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
    #expect(loaded == settings)
    #expect(loaded.speech.alwaysSpeakExtraKeys == "#@")
}

@Test func favouriteEmojiMoveLikeAList() {
    var favourites = FavoriteEmoji(["a", "b", "c", "d"])
    favourites.move(fromOffsets: [0], toOffset: 3)
    #expect(favourites.emoji == ["b", "c", "a", "d"])
    favourites.move(fromOffsets: [3], toOffset: 0)
    #expect(favourites.emoji == ["d", "b", "c", "a"])
    favourites.move(fromOffsets: [1, 2], toOffset: 4)
    #expect(favourites.emoji == ["d", "a", "b", "c"])
    favourites.move(fromOffsets: [9], toOffset: 0)
    #expect(favourites.emoji == ["d", "a", "b", "c"])
}
