import Foundation
import Testing
@testable import KeyboardCore

struct PersonalCorrectionsTests {
    let corrector = Autocorrector(words: [("the", 23), ("they", 20), ("culture", 14), ("cat", 15), ("hello", 15), ("thank", 15)])
    let neighbors: [Character: Set<Character>] = [:]

    private func list(_ pairs: [(String, String)], overrides: Bool = false) -> PersonalCorrections {
        PersonalCorrections(pairs: pairs.map { .init(typo: $0.0, intended: $0.1, overridesDictionary: overrides) })
    }

    private func fix(_ word: String, _ personal: PersonalCorrections?) -> String? {
        corrector.correction(for: word, neighbors: neighbors, personal: personal)
    }

    @Test func fixesAWordSeveralLettersOff() {
        let personal = list([("kulchur", "culture")])
        #expect(fix("kulchur", personal) == "culture")
        #expect(fix("kulchur", nil) == nil)
    }

    @Test func copiesCapitals() {
        let personal = list([("kulchur", "culture"), ("thankx", "thank you")])
        #expect(fix("Kulchur", personal) == "Culture")
        #expect(fix("KULCHUR", personal) == "CULTURE")
        #expect(fix("Thankx", personal) == "Thank you")
    }

    @Test func keepsANameAsWritten() {
        #expect(fix("qwrty", list([("qwrty", "Qwerty")])) == "Qwerty")
    }

    @Test func neverOverridesARealWordUnlessAsked() {
        #expect(fix("cat", list([("cat", "dog")])) == nil)
        #expect(fix("cat", list([("cat", "dog")], overrides: true)) == "dog")
    }

    @Test func fallsBackToTheBuiltInFix() {
        #expect(fix("teh", list([("kulchur", "culture")])) == "the")
    }

    @Test func personalPairWinsOverBuiltInFix() {
        #expect(fix("thee", list([("thee", "they")])) == "they")
    }

    @Test func rejectsInvalidPairs() {
        var personal = PersonalCorrections()
        let r773 = personal.add(.init(typo: "a", intended: "an"))
        #expect(!r773)
        let r691 = personal.add(.init(typo: "two words", intended: "x"))
        #expect(!r691)
        let r917 = personal.add(.init(typo: "abc1", intended: "x"))
        #expect(!r917)
        let r817 = personal.add(.init(typo: "same", intended: "Same"))
        #expect(!r817)
        let r271 = personal.add(.init(typo: "okay", intended: "line\nbreak"))
        #expect(!r271)
        #expect(personal.isEmpty)
        let r426 = personal.add(.init(typo: "  Teh ", intended: " the "))
        #expect(r426)
        #expect(personal.pair(for: "TEH")?.intended == "the")
    }

    @Test func addReplacesSameTypoAndEditRenames() {
        var personal = list([("abcd", "one")])
        personal.add(.init(typo: "abcd", intended: "two"))
        #expect(personal.count == 1)
        let renamed = personal.replace(typo: "abcd", with: .init(typo: "abce", intended: "three"))
        #expect(renamed)
        #expect(personal.pair(for: "abcd") == nil)
        #expect(personal.pair(for: "abce")?.intended == "three")
        let invalid = personal.replace(typo: "abce", with: .init(typo: "x", intended: "y"))
        #expect(!invalid)
        #expect(personal.pair(for: "abce") != nil)
        personal.remove(typo: "abce")
        #expect(personal.isEmpty)
    }

    @Test func importsTheFileFormatAndCountsSkipped() throws {
        let json = #"{"version":1,"pairs":[{"typo":"teh","intended":"the"},{"typo":"x","intended":"y"},{"typo":"bad1","intended":"z"},{"intended":"q"},{"typo":"noo","intended":"no","overridesDictionary":true}]}"#
        let result = try PersonalCorrections.parse(Data(json.utf8))
        #expect(result.corrections.count == 2)
        #expect(result.skipped == 3)
        #expect(result.corrections.pair(for: "noo")?.overridesDictionary == true)
        #expect(result.corrections.pair(for: "teh")?.overridesDictionary == false)
    }

    @Test func refusesFilesThatAreNotLists() {
        #expect(throws: PersonalCorrections.Problem.notAList) { try PersonalCorrections.parse(Data("[1,2]".utf8)) }
        #expect(throws: PersonalCorrections.Problem.notAList) { try PersonalCorrections.parse(Data("nonsense".utf8)) }
        #expect(throws: PersonalCorrections.Problem.tooLarge) {
            try PersonalCorrections.parse(Data(count: PersonalCorrections.maxBytes + 1))
        }
        let many = (0..<(PersonalCorrections.maxPairs + 1)).map { _ in #"{"typo":"ab","intended":"c"}"# }.joined(separator: ",")
        #expect(throws: PersonalCorrections.Problem.tooMany) {
            try PersonalCorrections.parse(Data(#"{"pairs":[\#(many)]}"#.utf8))
        }
    }

    @Test func exportRoundTrips() throws {
        let personal = list([("kulchur", "culture"), ("thankx", "thank you")])
        let back = try PersonalCorrections.parse(personal.exported()).corrections
        #expect(back == personal)
    }

    @Test func mergeAddsAndReplaces() {
        var a = list([("abcd", "one"), ("efgh", "two")])
        a.merge(list([("abcd", "uno"), ("ijkl", "three")]))
        #expect(a.count == 3)
        #expect(a.pair(for: "abcd")?.intended == "uno")
    }

    @Test func storeSavesLoadsAndDeletesWhenEmpty() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = PersonalCorrectionsStore(fileURL: url)
        #expect(store.load().isEmpty)
        try store.save(list([("kulchur", "culture")]))
        #expect(store.load().pair(for: "kulchur")?.intended == "culture")
        try store.save(PersonalCorrections())
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func olderSettingsStillLoadWithTheOptionOn() throws {
        let old = try JSONEncoder().encode(KeyboardSettings())
        var object = try #require(JSONSerialization.jsonObject(with: old) as? [String: Any])
        var typing = try #require(object["typing"] as? [String: Any])
        typing["personalCorrections"] = nil
        object["typing"] = typing
        let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: object))
        #expect(loaded.typing.personalCorrections)
    }
}
