import Testing
@testable import KeyboardCore

@Test func wordDeleteTakesTheWordAndTheSpacesAfterIt() {
    #expect(DeleteRules.wordSpan(before: "hello world") == "world")
    #expect(DeleteRules.wordSpan(before: "hello world  ") == "world  ")
    #expect(DeleteRules.wordSpan(before: "hello, ") == "hello, ")
    #expect(DeleteRules.wordSpan(before: "it's fine") == "fine")
    #expect(DeleteRules.wordSpan(before: "don't") == "don't")
    #expect(DeleteRules.wordSpan(before: "a... ") == "a... ")
    #expect(DeleteRules.wordSpan(before: "") == "")
    #expect(DeleteRules.wordSpan(before: "...") == "...")
}

@Test func wordDeleteNeverSwallowsALineBreak() {
    #expect(DeleteRules.wordSpan(before: "one\n") == "\n")
    #expect(DeleteRules.wordSpan(before: "one\ntwo ") == "two ")
    #expect(DeleteRules.wordSpan(before: "one\n\n") == "\n")
}

@Test func repeatingWordDeleteConsumesAllText() {
    var text = "Dear Sam, thanks for the note. See you soon!"
    var steps = 0
    while !text.isEmpty {
        let span = DeleteRules.wordSpan(before: text)
        #expect(!span.isEmpty)
        text.removeLast(span.count)
        steps += 1
    }
    #expect(steps == 9)
}

@Test func fastThresholdKeepsHalfASecondOfLetters() {
    #expect(DeleteRules.fastThreshold(requested: 2, repeatStart: 0.5) == 2)
    #expect(DeleteRules.fastThreshold(requested: 1, repeatStart: 0.9) == 1.4)
    #expect(DeleteRules.fastThreshold(requested: 0.2, repeatStart: 0.45) == 0.95)
}

@Test func wordsRepeatSlowerThanLettersButFollowTheSpeed() {
    #expect(DeleteRules.wordInterval(characterInterval: 0.03) == 0.3)
    #expect(DeleteRules.wordInterval(characterInterval: 0.12) == 0.3)
    #expect(DeleteRules.wordInterval(characterInterval: 0.2) == 0.5)
    #expect(DeleteRules.wordInterval(characterInterval: 0.4) == 0.6)
}

@Test func deletedWordsAreSpokenWholeInTheLowPitch() {
    var planner = SpeechPlanner()
    #expect(planner.deletedText("world  ") == [Utterance("world", pitch: .low)])
    #expect(planner.deletedText("hello, ") == [Utterance("hello", pitch: .low)])
    #expect(planner.deletedText(", ").count == 1)
    #expect(planner.deletedText(", ")[0].text.contains("comma"))
    #expect(planner.deletedText("") == [])
    var quiet = SpeechPlanner(settings: { var s = SpeechSettings(); s.speaksDeletedCharacters = false; return s }())
    #expect(quiet.deletedText("word") == [])
}

@Test func deletedTextShortensTheTypedRecord() {
    var planner = SpeechPlanner()
    _ = planner.inserted("h", contextBefore: nil)
    _ = planner.inserted("i", contextBefore: nil)
    _ = planner.deletedText("hi")
    #expect(planner.typedBuffer.isEmpty)
}
