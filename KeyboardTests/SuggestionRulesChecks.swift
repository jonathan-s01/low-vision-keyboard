import XCTest

final class SuggestionRulesChecks: XCTestCase {
    func testPartialWord() {
        XCTAssertEqual(SuggestionRules.partialWord(in: "hello wor"), "wor")
        XCTAssertEqual(SuggestionRules.partialWord(in: "hello "), "")
        XCTAssertEqual(SuggestionRules.partialWord(in: "don'"), "don'")
        XCTAssertEqual(SuggestionRules.partialWord(in: "say 'hel"), "hel")
        XCTAssertEqual(SuggestionRules.partialWord(in: "3rd"), "")
        XCTAssertEqual(SuggestionRules.partialWord(in: "hi @jo"), "")
        XCTAssertEqual(SuggestionRules.partialWord(in: "#tag"), "")
        XCTAssertEqual(SuggestionRules.partialWord(in: ""), "")
    }

    func testPreviousWord() {
        XCTAssertEqual(SuggestionRules.previousWord(before: "wor", in: "hello wor"), "hello")
        XCTAssertEqual(SuggestionRules.previousWord(before: "", in: "thank you "), "you")
        XCTAssertNil(SuggestionRules.previousWord(before: "wor", in: "wor"))
        XCTAssertNil(SuggestionRules.previousWord(before: "wor", in: "end.\nwor"))
        XCTAssertNil(SuggestionRules.previousWord(before: "wor", in: "(wor"))
        XCTAssertTrue(SuggestionRules.previousWordMayBeCut(in: "ting is wor", tailLength: 11) == false)
        XCTAssertTrue(SuggestionRules.previousWordMayBeCut(in: "abcdefghijk", tailLength: 11))
    }

    func testAcceptanceAndUndo() {
        XCTAssertEqual(SuggestionRules.acceptance(typed: "th", word: "the"), .init(deleteCount: 2, insert: "the "))
        XCTAssertEqual(SuggestionRules.acceptance(typed: "", word: "you"), .init(deleteCount: 0, insert: "you "))
        XCTAssertEqual(SuggestionRules.undo(typed: "th", word: "the"), .init(deleteCount: 4, insert: "th"))
        XCTAssertEqual(SuggestionRules.undo(typed: "", word: "you"), .init(deleteCount: 4, insert: ""))
    }

    func testNextWordsOnlyAfterOneSpaceAfterAWord() {
        XCTAssertTrue(SuggestionRules.offersNextWords(after: "thank "))
        XCTAssertFalse(SuggestionRules.offersNextWords(after: "thank"))
        XCTAssertFalse(SuggestionRules.offersNextWords(after: "end. "))
        XCTAssertFalse(SuggestionRules.offersNextWords(after: "a\n"))
        XCTAssertFalse(SuggestionRules.offersNextWords(after: " "))
    }
}
