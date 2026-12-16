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

    @Test func movesUpAndDownKeepingTheColumn() {
        // Up: same column on the paragraph above, or its end when that is shorter.
        #expect(passed(.lineUp, "ab\ncd", "") == "\ncd")
        #expect(passed(.lineUp, "a\nxyz", "") == "\nxyz")
        #expect(passed(.lineUp, "abcd\nxy", "z") == "cd\nxy")
        #expect(passed(.lineUp, "one\ntwo\nth", "ree") == "o\nth")
        #expect(passed(.lineUp, "\n\nab", "") == "\nab")
        #expect(passed(.lineUp, "ab\n", "") == "ab\n")
        // Down.
        #expect(passed(.lineDown, "ab", "c\nxyz") == "c\nxy")
        #expect(passed(.lineDown, "xyz", "\nab") == "\nab")
        #expect(passed(.lineDown, "", "ab\n\ncd") == "ab\n")
        #expect(passed(.lineDown, "ab", "\nxyz\nmore") == "\nxy")
    }

    @Test func goesToTheStartOrEndWithNoLineAboveOrBelow() {
        #expect(passed(.lineUp, "just one line", "!") == "just one line")
        #expect(passed(.lineDown, "just ", "one line") == "one line")
        #expect(passed(.lineUp, "", "x") == "")
        #expect(passed(.lineDown, "x", "") == "")
        #expect(CursorMovement.utterance(for: .lineUp, passed: "").text == "start")
        #expect(CursorMovement.utterance(for: .lineDown, passed: "").text == "end")
    }

    @Test func countsColumnsInCharactersAndMovesInUTF16() {
        // An astronaut emoji is one character but several UTF-16 units.
        let before = "a👩‍🚀b\nc👩‍🚀"
        let up = passed(.lineUp, before, "")
        #expect(up == "b\nc👩‍🚀")
        #expect(up.utf16.count > up.count)
        #expect(passed(.lineDown, "a👩‍🚀", "b\nc👩‍🚀d") == "b\nc👩‍🚀")
        // Windows line endings are one character.
        #expect(passed(.lineUp, "ab\r\ncd", "") == "\r\ncd")
    }

    @Test func findsTheDestinationLineAndTheLastWord() {
        #expect(CursorMovement.destinationLine(for: .lineUp, before: "first\nsecond\nth", after: "") == "second")
        #expect(CursorMovement.destinationLine(for: .lineUp, before: "only", after: "") == nil)
        #expect(CursorMovement.destinationLine(for: .lineDown, before: "a", after: "b\nnext line\nmore") == "next line")
        #expect(CursorMovement.lastWord(in: "Say hello, ") == "hello")
        #expect(CursorMovement.lastWord(in: "don't ") == "don't")
        #expect(CursorMovement.lastWord(in: "word") == "word")
        #expect(CursorMovement.lastWord(in: "  ") == "")
        #expect(CursorMovement.lastWord(in: "") == "")
    }
}

struct WordAndSentenceAtCursorTests {
    @Test func previousAndNextWordMovesUseTheDeleteWordRules() {
        // Without line breaks, passing a word backwards covers exactly what word delete removes.
        for before in ["say don't, ", "hello", "hello  ", "a, b", "  ", "it’s fine. ", "x!!"] {
            #expect(CursorMovement.passedText(for: .wordBack, before: before, after: "") == DeleteRules.wordSpan(before: before),
                    "\(before)")
        }
        // Forwards is the mirror: spaces and punctuation first, then one word.
        #expect(CursorMovement.passedText(for: .wordForward, before: "", after: "  , it's here") == "  , it's")
        #expect(CursorMovement.passedText(for: .wordForward, before: "", after: "") == "")
        #expect(CursorMovement.passedText(for: .wordBack, before: "", after: "x") == "")
    }

    @Test func findsTheWordAtTheCursor() {
        #expect(CursorMovement.wordAtCursor(before: "say hel", after: "lo there") == "hello")
        #expect(CursorMovement.wordAtCursor(before: "say hello", after: " there") == "hello")
        #expect(CursorMovement.wordAtCursor(before: "say ", after: "hello") == "hello")
        #expect(CursorMovement.wordAtCursor(before: "say hello, ", after: " there") == "hello")
        #expect(CursorMovement.wordAtCursor(before: "", after: "  go on") == "go")
        #expect(CursorMovement.wordAtCursor(before: "", after: "") == "")
        #expect(CursorMovement.wordAtCursor(before: "?! ", after: "") == "")
    }

    @Test func findsTheSentenceAtTheCursor() {
        let text = "First one. Second one? Third"
        #expect(CursorMovement.sentenceAtCursor(before: "First", after: " one. Second one? Third") == "First one.")
        #expect(CursorMovement.sentenceAtCursor(before: "First one.", after: " Second one? Third") == "First one.")
        #expect(CursorMovement.sentenceAtCursor(before: "First one. ", after: "Second one? Third") == "Second one?")
        #expect(CursorMovement.sentenceAtCursor(before: "First one. Second one? Th", after: "ird") == "Third")
        #expect(CursorMovement.sentenceAtCursor(before: text, after: "") == "Third")
        #expect(CursorMovement.sentenceAtCursor(before: "", after: "") == "")
        #expect(CursorMovement.sentenceAtCursor(before: "  ", after: "\n") == "")
    }
}
