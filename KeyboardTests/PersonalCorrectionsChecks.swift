import KeyboardCore
import XCTest

final class PersonalCorrectionsChecks: XCTestCase {
    private let corrector = Autocorrector(words: [("the", 23), ("culture", 14), ("cat", 15)])
    private let personal = PersonalCorrections(pairs: [
        .init(typo: "kulchur", intended: "culture"),
        .init(typo: "cat", intended: "dog"),
    ])

    private func correct(_ word: String, restored: Set<String> = [], isName: Bool = false) -> String? {
        AutocorrectRules.correction(for: word, restored: restored, lexicon: LexiconIndex(), isName: isName) {
            corrector.correction(for: $0, neighbors: [:], personal: personal)
        }
    }

    func testPersonalPairFixesTheWordAndKeepsCapitals() {
        XCTAssertEqual(correct("kulchur"), "culture")
        XCTAssertEqual(correct("Kulchur"), "Culture")
    }

    func testDeleteAfterCorrectionKeepsWhatWasTyped() {
        XCTAssertNil(correct("kulchur", restored: ["kulchur"]))
    }

    func testRealWordsAreNotChanged() {
        XCTAssertNil(correct("cat"))
    }

    func testNamesAreLeftAlone() {
        XCTAssertNil(correct("Kulchur", isName: true))
    }

    func testBuiltInFixStillWorks() {
        XCTAssertEqual(correct("teh"), "the")
    }
}
