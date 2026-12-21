import KeyboardCore
import SwiftUI

struct EmojiKeyboardSettingsView: View {
    @Environment(AppModel.self) private var model

    /// The slider's lowest stop means automatic, which the setting stores as 0.
    private static let barHeightRange = 40.0...TypingSettings.emojiCategoryBarHeightRange.upperBound

    private static func barHeightText(_ height: Double) -> String {
        height == 0 ? "Automatic, like the letters keyboard's bottom row" : "\(Int(height)) points"
    }

    var body: some View {
        let typing = model.settings.typing
        Form {
            Section {
                SettingSlider(title: "Emoji size",
                              valueText: "\(Int(typing.emojiSize)) points",
                              detail: "The size of emoji in the favourites and categories.",
                              value: model.binding(\.typing.emojiSize), range: 24...80, step: 2)
                SettingSlider(title: "Emoji size in search results",
                              valueText: "\(Int(typing.emojiSearchSize)) points",
                              detail: "Smaller than the page, so more results show above the search keys.",
                              value: model.binding(\.typing.emojiSearchSize), range: 20...64, step: 2)
                SettingSlider(title: "Emoji keyboard height",
                              valueText: "\(Int((typing.emojiKeyboardHeightFraction * 100).rounded())) percent of the screen height",
                              detail: "Only for the Accessible Emoji keyboard. Searching makes it taller for a while.",
                              value: model.binding(\.typing.emojiKeyboardHeightFraction), range: 0.25...0.6, step: 0.01)
                SettingSlider(title: "Emoji keyboard bottom bar height",
                              valueText: Self.barHeightText(typing.emojiCategoryBarHeight),
                              detail: "The row with search, the categories and delete. Automatic matches the bottom row of the letters keyboard.",
                              value: Binding(
                                get: { typing.emojiCategoryBarHeight == 0 ? Self.barHeightRange.lowerBound : typing.emojiCategoryBarHeight },
                                set: { value in
                                    model.edit { $0.typing.emojiCategoryBarHeight = value <= Self.barHeightRange.lowerBound ? 0 : value }
                                }),
                              range: Self.barHeightRange, step: 4)
            } footer: {
                Text("Add Accessible Emoji as a second keyboard in Setup.")
            }
        }
        .navigationTitle("Emoji keyboard")
    }
}
