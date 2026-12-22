import Foundation
import Testing
@testable import KeyboardCore

@Test func favoritesKeepTheirOrderAndLimit() {
    var favorites = FavoriteEmoji(["1", "2", "3", "2"])
    #expect(favorites.emoji == ["1", "2", "3"])
    favorites.move(from: 0, to: 2)
    #expect(favorites.emoji == ["2", "3", "1"])
    favorites.remove(at: 9)
    for number in 4...30 { favorites.add("\(number)") }
    #expect(favorites.emoji.count == FavoriteEmoji.capacity)
    #expect(FavoriteEmoji().emoji.count == 10)
    #expect(FavoriteEmoji.capacity == 15)
}

@Test func favouritesSavedWithTheOldLimitOfTenStillLoadAndCanGrow() throws {
    var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as! [String: Any]
    let ten = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    old["favoriteEmoji"] = ten
    var typing = old["typing"] as! [String: Any]
    typing.removeValue(forKey: "emojiSearchSize")
    old["typing"] = typing
    let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: old))
    #expect(loaded.favoriteEmoji.emoji == ten)
    #expect(loaded.typing.emojiSearchSize == TypingSettings().emojiSearchSize)
    #expect(loaded.typing.emojiSearchSize < loaded.typing.emojiSize)
    var grown = loaded.favoriteEmoji
    for number in 10..<30 { grown.add("e\(number)") }
    #expect(grown.emoji.count == 15)
}

@Test func recentEmojiGoNewestFirstWithoutRepeatsAndStayWithinTheLimit() {
    var recents = RecentEmoji()
    for item in ["a", "b", "c", "a"] { recents.use(item) }
    #expect(recents.emoji == ["a", "c", "b"])
    for number in 0..<50 { recents.use("e\(number)") }
    #expect(recents.emoji.count == RecentEmoji.capacity)
    #expect(recents.emoji.first == "e49")
    recents.use("")
    #expect(recents.emoji.count == RecentEmoji.capacity)
    #expect(RecentEmoji(["x", "y"]).emoji == ["x", "y"])
}

@Test func recentEmojiSurviveSavingAndNeverTouchFavourites() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: url) }
    let store = RecentEmojiStore(fileURL: url)
    #expect(store.load().emoji.isEmpty)
    let favourites = FavoriteEmoji()
    var recents = RecentEmoji()
    recents.use("🐶")
    try store.save(recents)
    #expect(store.load() == recents)
    #expect(favourites == FavoriteEmoji())
    try Data("broken".utf8).write(to: url)
    #expect(store.load().emoji.isEmpty)
}

@Test func settingsSurviveSaving() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: url) }
    let store = SettingsStore(fileURL: url)
    #expect(try store.load() == nil)
    var settings = KeyboardSettings(savedText: [SavedText(name: "Email", text: "me@example.com")])
    settings.activeThemeID = Theme.starters[2].id
    settings.favoriteEmoji.move(from: 0, to: 5)
    try store.save(settings)
    #expect(try store.load() == settings)
    try Data("broken".utf8).write(to: url)
    #expect(throws: (any Error).self) { try store.load() }
}

@Test func missingThemeFallsBack() {
    #expect(KeyboardSettings(themes: [], activeThemeID: UUID()).activeTheme == Theme.starters[0])
}

@Test func starterThemesAreReadableOnEveryPage() {
    for theme in Theme.starters {
        for page in KeyboardPage.allCases {
            guard let layout = KeyboardLayout.layout(for: page) else { continue }
            #expect(theme.contrastIssues(in: layout, minimum: 7).isEmpty, "\(theme.name) \(page)")
        }
    }
}

@Test func olderSettingsKeepWorking() throws {
    var settings = KeyboardSettings(savedText: [SavedText(name: "Email", text: "me@example.com")])
    settings.themes[0].keySpacing = 9
    settings.themes[1].bubbleSize = .large
    settings.typing.deleteFastDelay = 3
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var typing = json["typing"] as! [String: Any]
    typing["arrangement"] = nil
    json["typing"] = typing
    json["speech"] = nil
    let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: json))
    #expect(loaded == settings)
}

@Test func darkThemeIsOptional() {
    var settings = KeyboardSettings()
    #expect(settings.theme(isDark: true) == settings.activeTheme)
    settings.darkThemeID = Theme.starters[1].id
    #expect(settings.theme(isDark: true) == Theme.starters[1])
    #expect(settings.theme(isDark: false) == settings.activeTheme)
    settings.darkThemeID = UUID()
    #expect(settings.theme(isDark: true) == settings.activeTheme)
}

@Test func settingsFromBeforeBubblesStillLoad() throws {
    let settings = KeyboardSettings()
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var typing = json["typing"] as! [String: Any]
    typing["directTouchWithVoiceOver"] = nil
    typing["deleteFastDelay"] = nil
    typing["speakLastWordDelay"] = nil
    json["typing"] = typing
    let data = try JSONSerialization.data(withJSONObject: json)
    #expect(String(decoding: data, as: UTF8.self).contains("deleteFastDelay") == false)
    let loaded = try KeyboardSettings.decoded(from: data)
    #expect(loaded.typing.deleteFastDelay == 2)
    #expect(loaded.typing.directTouchWithVoiceOver == false)
    #expect(loaded.typing.speakLastWordDelay == 0.25)
    #expect(loaded.themes == settings.themes)
}

@Test func bubbleStyleFollowsTheKeyUnlessSet() {
    let base = Theme.starters[0].base
    #expect(base.effectiveBubbleBackground == base.background)
    #expect(base.effectiveBubbleScale == 1)
    let styled = base.applying(KeyStyle(bubbleBackground: .white, bubbleScale: 1.5))
    #expect(styled.effectiveBubbleBackground == .white)
    #expect(styled.effectiveBubbleText == base.text)
    #expect(styled.effectiveBubbleScale == 1.5)
}

@Test func themesFromBeforeTheNumberRowGapStillLoad() throws {
    let settings = KeyboardSettings()
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var themes = json["themes"] as! [[String: Any]]
    for index in themes.indices {
        themes[index]["numberRowGap"] = nil
        themes[index]["numberRowDivider"] = nil
    }
    json["themes"] = themes
    let data = try JSONSerialization.data(withJSONObject: json)
    let text = String(decoding: data, as: UTF8.self)
    #expect(!text.contains("numberRowGap") && !text.contains("numberRowDivider"))
    let loaded = try KeyboardSettings.decoded(from: data)
    #expect(loaded == settings)
    #expect(loaded.themes[0].numberRowGap == Theme.standardNumberRowGap)
    #expect(loaded.themes[0].numberRowDivider == NumberRowDivider())
}

@Test func numberRowSettingsSurviveSaving() throws {
    var settings = KeyboardSettings()
    settings.themes[0].numberRowGap = 22
    settings.themes[0].lines = KeyLines(migrating: NumberRowDivider(isOn: true, color: .white, thickness: 4))
    let loaded = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
    #expect(loaded.themes[0].numberRowGap == 22)
    #expect(loaded.themes[0].numberRowDivider == NumberRowDivider(isOn: true, color: .white, thickness: 4))
}

@Test func deleteFastDelayStartsAtTwoSeconds() {
    #expect(TypingSettings().deleteFastDelay == 2)
}

@Test func keySpacingAndBubbleSizeLiveInThemes() throws {
    var settings = KeyboardSettings()
    #expect(settings.themes.allSatisfy { $0.keySpacing == 4 && $0.bubbleSize == .medium })
    settings.themes[1].keySpacing = 11
    settings.themes[1].bubbleSize = .huge
    let loaded = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
    #expect(loaded.themes[1].keySpacing == 11)
    #expect(loaded.themes[1].bubbleSize == .huge)
    #expect(loaded.themes[0].keySpacing == 4)
    let typing = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings.typing)) as! [String: Any]
    #expect(typing["keySpacing"] == nil && typing["keyPopupSize"] == nil)
}

@Test func globalSpacingAndBubbleSizeCopyIntoEveryTheme() throws {
    let settings = KeyboardSettings()
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var themes = json["themes"] as! [[String: Any]]
    for index in themes.indices {
        themes[index]["keySpacing"] = nil
        themes[index]["bubbleSize"] = nil
    }
    json["themes"] = themes
    var typing = json["typing"] as! [String: Any]
    typing["keySpacing"] = 9.0
    typing["keyPopupSize"] = "huge"
    json["typing"] = typing
    let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: json))
    #expect(loaded.themes.count == settings.themes.count)
    #expect(loaded.themes.allSatisfy { $0.keySpacing == 9 && $0.bubbleSize == .huge })
    // Nothing else changes, and saving then loading again keeps the copied values.
    #expect(loaded.themes.map(\.name) == settings.themes.map(\.name))
    let again = try KeyboardSettings.decoded(from: JSONEncoder().encode(loaded))
    #expect(again == loaded)
}

@Test func oldSettingsWithoutThemesStillGetTheGlobalLook() throws {
    let data = Data(#"{"typing":{"keySpacing":2,"keyPopupSize":"small"}}"#.utf8)
    let loaded = try KeyboardSettings.decoded(from: data)
    #expect(loaded.themes.count == Theme.starters.count)
    #expect(loaded.themes.allSatisfy { $0.keySpacing == 2 && $0.bubbleSize == .small })
}

@Test func aThemesOwnLookBeatsTheOldGlobalValues() throws {
    var settings = KeyboardSettings()
    settings.themes[0].keySpacing = 7
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    var themes = json["themes"] as! [[String: Any]]
    themes[1]["keySpacing"] = nil
    json["themes"] = themes
    json["typing"] = ["keySpacing": 9.0]
    let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: json))
    #expect(loaded.themes[0].keySpacing == 7)
    #expect(loaded.themes[1].keySpacing == 9)
}

@Test func favouritesSavedWithTheOldLimitOfTwentyKeepTheFirstFifteen() throws {
    var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as! [String: Any]
    let twenty = (1...20).map { "e\($0)" }
    old["favoriteEmoji"] = twenty
    let loaded = try KeyboardSettings.decoded(from: JSONSerialization.data(withJSONObject: old))
    #expect(loaded.favoriteEmoji.emoji == Array(twenty.prefix(15)))
}

@Test func suggestionsAreOffByDefaultAndOlderFilesLoadWithoutThem() throws {
    #expect(KeyboardSettings().suggestions.enabled == false)
    var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardSettings())) as? [String: Any])
    object.removeValue(forKey: "suggestions")
    let old = try JSONSerialization.data(withJSONObject: object)
    #expect(try JSONDecoder().decode(KeyboardSettings.self, from: old).suggestions == SuggestionSettings())
    #expect(try KeyboardSettings.decoded(from: old).suggestions == SuggestionSettings())
    // A struct from an older version with only some fields still loads.
    let partial = try JSONDecoder().decode(SuggestionSettings.self, from: Data(#"{"enabled":true,"count":2}"#.utf8))
    #expect(partial.enabled && partial.count == 2 && partial.textSize == 28 && partial.suggestsNextWords)
}

@Test func suggestionLookIsClampedAndBigEnoughForFewerWords() {
    var options = SuggestionSettings()
    options.count = 9
    options.textSize = 500
    #expect(options.clamped.count == 3 && options.clamped.textSize == 48)
    options.count = 0
    options.textSize = .nan
    #expect(options.clamped.count == 1 && options.clamped.textSize == 28)
    var three = SuggestionSettings(), one = SuggestionSettings()
    three.count = 3
    one.count = 1
    #expect(one.fontSize(buttonHeight: 100) > three.fontSize(buttonHeight: 100))
    #expect(one.fontSize(buttonHeight: 30) <= 30 * SuggestionSettings.heightShare)
    #expect(three.usesBold(systemBoldText: true) && !three.usesBold(systemBoldText: false))
}
