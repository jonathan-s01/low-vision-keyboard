import Testing
@testable import KeyboardCore

struct CursorTests {
    private func passed(_ move: CursorMove, _ before: String, _ after: String) -> String {
        CursorMovement.passedText(for: move, before: before, after: after)
    }

    @Test func movesByCharacterWordAndParagraph() {
        #expect(passed(.characterBack, "hi👩‍🚀", "") == "👩‍🚀")
        #expect(passed(.characterForward, "", "you") == "y")
        #expect(passed(.wordBack, "say don't, ", "x") == "don't, ")
        #expect(passed(.wordForward, "x", ", then go") == ", then")
        #expect(passed(.paragraphStart, "one\ntwo three", "") == "two three")
        #expect(passed(.paragraphEnd, "", " four\nfive") == " four")
        for move in CursorMove.allCases { #expect(passed(move, "", "") == "") }
    }

    @Test func saysWhatWasPassed() {
        #expect(CursorMovement.utterance(for: .characterBack, passed: "A").text == "cap A")
        #expect(CursorMovement.utterance(for: .characterBack, passed: " ").text == "space")
        #expect(CursorMovement.utterance(for: .characterBack, passed: "\n").text == "new line")
        #expect(CursorMovement.utterance(for: .wordBack, passed: "hello ").text == "hello")
        #expect(CursorMovement.utterance(for: .wordBack, passed: "") == Utterance("start", pitch: .low))
        #expect(CursorMovement.utterance(for: .paragraphEnd, passed: "") == Utterance("end", pitch: .low))
    }

    @Test func findsTheLastSentence() {
        #expect(CursorMovement.lastSentence(in: "First one. Second one? ") == "Second one?")
        #expect(CursorMovement.lastSentence(in: "First one. Not done") == "Not done")
        #expect(CursorMovement.lastSentence(in: " ") == "")
    }
}
