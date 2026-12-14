import Testing
@testable import KeyboardCore

@Test func everyKeyIDIsUniqueWithinItsPage() {
    for page in KeyboardPage.allCases {
        guard let layout = KeyboardLayout.layout(for: page) else { continue }
        let ids = layout.rows.flatMap { $0 }.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(layout.rows.count == 4)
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
