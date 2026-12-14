import Testing
@testable import KeyboardCore

struct EmojiTests {
    @Test func bundledListHasUnicodesCategories() throws {
        let catalog = try EmojiCatalog.bundled()
        #expect(catalog.categories.map(\.name) == [
            "Smileys & Emotion", "People & Body", "Animals & Nature", "Food & Drink",
            "Travel & Places", "Activities", "Objects", "Symbols", "Flags",
        ])
        let all = catalog.categories.flatMap(\.emoji)
        #expect(all.count > 1800)
        #expect(Set(all.map(\.character)).count == all.count)
        #expect(all.first?.character == "😀")
        #expect(catalog.name(of: "👋🏽") == "waving hand")
        for favorite in FavoriteEmoji().emoji { #expect(catalog.name(of: favorite) != nil) }
    }

    @Test func leavesOutWhatTheDeviceCannotDraw() {
        #expect(EmojiCatalog.canDraw("👩‍🚀"))
        #expect(!EmojiCatalog.canDraw("😀😀"))
        let catalog = EmojiCatalog(text: "A\t1.0\tx\tname\t\nA\t1.0\ty\tother\t\nbroken", isSupported: { $0 == "x" })
        #expect(catalog.categories.flatMap(\.emoji).map(\.name) == ["name"])
    }
}
