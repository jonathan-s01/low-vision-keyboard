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
