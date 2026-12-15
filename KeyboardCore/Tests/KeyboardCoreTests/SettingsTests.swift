import Foundation
import Testing
@testable import KeyboardCore

@Test func favoritesKeepTheirOrderAndLimit() {
    var favorites = FavoriteEmoji(["1", "2", "3", "2"])
    #expect(favorites.emoji == ["1", "2", "3"])
    favorites.move(from: 0, to: 2)
    #expect(favorites.emoji == ["2", "3", "1"])
    favorites.remove(at: 9)
    for number in 4...20 { favorites.add("\(number)") }
    #expect(favorites.emoji.count == FavoriteEmoji.capacity)
    #expect(FavoriteEmoji().emoji.count == FavoriteEmoji.capacity)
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
    settings.typing.keySpacing = 9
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
    typing["keyPopupSize"] = nil
    typing["directTouchWithVoiceOver"] = nil
    typing["speakLastWordDelay"] = nil
    json["typing"] = typing
    let data = try JSONSerialization.data(withJSONObject: json)
    #expect(String(decoding: data, as: UTF8.self).contains("bubble") == false)
    let loaded = try KeyboardSettings.decoded(from: data)
    #expect(loaded.typing.keyPopupSize == .medium)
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
    settings.themes[0].numberRowDivider = NumberRowDivider(isOn: true, color: .white, thickness: 4)
    let loaded = try KeyboardSettings.decoded(from: JSONEncoder().encode(settings))
    #expect(loaded.themes[0].numberRowGap == 22)
    #expect(loaded.themes[0].numberRowDivider == NumberRowDivider(isOn: true, color: .white, thickness: 4))
}
