import XCTest
@testable import AccessibleKeyboard

final class LicencesTests: XCTestCase {
    private func fileText(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appendingPathComponent("licenses/\(name)"), encoding: .utf8)
        return text.trimmingCharacters(in: .newlines)
    }

    func testTextsMatchLicenseFiles() throws {
        XCTAssertEqual(Licences.symSpell.text.trimmingCharacters(in: .newlines), try fileText("SymSpell.txt"))
        XCTAssertEqual(Licences.unicode.text.trimmingCharacters(in: .newlines), try fileText("Unicode.txt"))
        XCTAssertEqual(Licences.ccBy4.text.trimmingCharacters(in: .newlines), try fileText("CC-BY-4.0.txt"))
    }

    func testEmojiCheck() {
        XCTAssertTrue(EmojiCheck.isSingleEmoji("😀"))
        XCTAssertTrue(EmojiCheck.isSingleEmoji("❤️"))
        XCTAssertTrue(EmojiCheck.isSingleEmoji("👍🏽"))
        XCTAssertFalse(EmojiCheck.isSingleEmoji("1"))
        XCTAssertFalse(EmojiCheck.isSingleEmoji("a"))
        XCTAssertFalse(EmojiCheck.isSingleEmoji("😀😀"))
        XCTAssertNotNil(EmojiCheck.problem(with: "😀😀"))
        XCTAssertNil(EmojiCheck.problem(with: ""))
    }
}
