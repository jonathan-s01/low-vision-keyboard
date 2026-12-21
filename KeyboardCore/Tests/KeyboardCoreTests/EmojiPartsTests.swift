import Foundation
import Testing
@testable import KeyboardCore

struct EmojiPartsTests {
    @Test func theEmojiLayoutHasEveryPartWithStableIDs() {
        let ids = KeyboardLayout.emojiKeyboard.rows.flatMap { $0 }.map(\.id)
        #expect(Set(ids) == Set([
            "emoji.favourite", "emoji.recent", "emoji.cell", "emoji.heading", "emoji.search",
            "emoji.categoryBar", "emoji.category", "emoji.categorySelected", "backspace", "nextKeyboard",
        ]))
        #expect(ids.count == Set(ids).count)
        #expect(Set(ids) == EmojiPart.allIDs)
        #expect(KeyboardLayout.emojiKeyboard.page == .emoji)
        // Every part can be spoken in the theme editor.
        #expect(KeyboardLayout.emojiKeyboard.rows.flatMap { $0 }.allSatisfy { !$0.spokenName.isEmpty })
    }

    @Test func withoutRulesTheLookIsTodaysLook() {
        for theme in Theme.starters {
            let delete = theme.style(forEmojiPart: .search)
            let letters = KeyboardLayout.letters
            let position = letters.position(of: "backspace")!
            #expect(delete == theme.style(for: letters.rows[position.row][position.column], at: position))
            #expect(theme.style(forEmojiPart: .category) == delete)
            #expect(theme.style(forEmojiPart: .categorySelected) == delete)
            #expect(theme.style(forEmojiPart: .cell) == theme.base)
            #expect(theme.style(forEmojiPart: .favourite) == theme.base)
            #expect(theme.style(forEmojiPart: .recent) == theme.base)
            #expect(theme.style(forEmojiPart: .categoryBar).background.alpha == 0)
            #expect(theme.emojiOverride(for: .cell) == nil)
        }
    }

    @Test func onlyRulesNamingAPartReachIt() {
        var theme = Theme.starters[0]
        let red = RGBAColor(red: 1, green: 0, blue: 0)
        theme.rules = [
            StyleRule(selector: .all, style: KeyStyle(background: .white)),
            StyleRule(selector: .category(.action), style: KeyStyle(background: .white)),
            StyleRule(selector: .keys(["emoji.cell"]), style: KeyStyle(background: red)),
        ]
        #expect(theme.style(forEmojiPart: .cell).background == red)
        // Favourites and recent follow the other emoji until they have their own rule.
        #expect(theme.style(forEmojiPart: .favourite).background == red)
        theme.rules.append(StyleRule(selector: .keys(["emoji.favourite"]), style: KeyStyle(background: .black)))
        #expect(theme.style(forEmojiPart: .favourite).background == .black)
        #expect(theme.style(forEmojiPart: .recent).background == red)
        // The general rules never touched the other parts.
        #expect(theme.style(forEmojiPart: .categoryBar).background.alpha == 0)
        // The grid and the editor ask through the key.
        let key = KeyboardLayout.emojiKeyboard.rows[1][2]
        #expect(theme.style(for: key, at: KeyPosition(row: 1, column: 2)).background == red)
    }

    @Test func settingsSavedWithoutTheBarHeightStillLoad() throws {
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as! [String: Any]
        var typing = old["typing"] as! [String: Any]
        typing.removeValue(forKey: "emojiCategoryBarHeight")
        old["typing"] = typing
        let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: old))
        #expect(loaded.typing.emojiCategoryBarHeight == 0)
        #expect(TypingSettings.emojiCategoryBarHeightRange.lowerBound >= 44)
    }

    @Test func generalSelectorsSkipTheEmojiParts() {
        let layout = KeyboardLayout.emojiKeyboard
        #expect(KeySelector.all.keyIDs(in: layout).sorted() == ["backspace", "nextKeyboard"])
        #expect(KeySelector.keys(["emoji.cell", "z"]).keyIDs(in: layout) == ["emoji.cell"])
    }
}
