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

@Test func speaksEachLetterThenTheWord() {
    var planner = SpeechPlanner()
    #expect(planner.inserted("h", contextBefore: "") == "h")
    #expect(planner.inserted("i", contextBefore: "h") == "i")
    #expect(planner.inserted(" ", contextBefore: "hi") == "hi")
    #expect(planner.inserted(" ", contextBefore: "hi ") == "space")
}

@Test func speaksWordAndPunctuation() {
    var planner = SpeechPlanner()
    #expect(planner.inserted("!", contextBefore: "say don't") == "don't, exclamation mark")
}

@Test func deletingSpeaksTheRemainingWord() {
    var planner = SpeechPlanner()
    #expect(planner.deletedBackward(contextBefore: "say hello") == "o, hell")
    #expect(planner.deletedBackward(contextBefore: "a") == "a")
    #expect(planner.deletedBackward(contextBefore: "") == nil)
}

@Test func hiddenTextFallsBackToWhatWasTyped() {
    var planner = SpeechPlanner()
    _ = planner.inserted("c", contextBefore: nil)
    _ = planner.inserted("a", contextBefore: nil)
    _ = planner.inserted("t", contextBefore: nil)
    #expect(planner.deletedBackward(contextBefore: nil) == "t, ca")
    planner.reset()
    #expect(planner.deletedBackward(contextBefore: nil) == nil)
}

@Test func eachSpeechSettingCanBeTurnedOff() {
    var settings = SpeechSettings()
    settings.speaksCharacters = false
    settings.speaksDeletedCharacters = false
    var planner = SpeechPlanner(settings: settings)
    #expect(planner.inserted("a", contextBefore: "") == nil)
    #expect(planner.inserted(" ", contextBefore: "cat") == "cat")
    #expect(planner.deletedBackward(contextBefore: "cat") == "ca")
    planner.settings.speaksWords = false
    planner.settings.speaksRemainingWord = false
    #expect(planner.inserted(" ", contextBefore: "cat") == nil)
    #expect(planner.deletedBackward(contextBefore: "cat") == nil)
}
