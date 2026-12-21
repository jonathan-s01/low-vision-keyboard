import KeyboardCore
import SwiftUI

struct TypingView: View {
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
                SettingToggle(title: "Type when I touch a key",
                              detail: "Keys type as soon as your finger lands, not when it lifts. This turns swipe typing off.",
                              isOn: model.binding(\.typing.typesOnTouch))
                SettingToggle(title: "Swipe typing",
                              detail: typing.typesOnTouch
                                  ? "Off while typing on touch is on."
                                  : "Slide through the letters of a word, then lift to type it.",
                              isOn: Binding(get: { typing.allowsSwipe },
                                            set: { value in model.edit { $0.typing.swipeTyping = value } }))
                    .disabled(typing.typesOnTouch)
                SettingSlider(title: "Swipe trail thickness",
                              valueText: typing.swipeTrailWidth == 0 ? "Hidden"
                                  : "\(Int(typing.swipeTrailWidth)) points",
                              detail: "The line that follows your finger. Set to 0 to hide it.",
                              value: model.binding(\.typing.swipeTrailWidth), range: 0...20, step: 1)
                    .disabled(!typing.allowsSwipe)
                SettingSlider(title: "Rest time before sliding between keys",
                              valueText: seconds(typing.restDelay),
                              detail: "Rest your finger this long, then slide to find a key. Moving straight away swipes a word.",
                              value: model.binding(\.typing.restDelay), range: 0.1...1, step: 0.05)
                    .disabled(!typing.allowsSwipe)
                NavigationLink(value: Destination.swipePractice) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Swipe practice")
                        Text(typing.swipeOffset.isZero
                             ? "Swipe about 30 words to find out whether you land a little high, low, left or right, and fix it."
                             : "A correction is on. \(SwipePracticeWords.describe(typing.swipeOffset))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                }
                .disabled(!typing.allowsSwipe)
                SettingToggle(title: "Delete removes a whole swiped word",
                              detail: "Applies when you delete straight after a swipe.",
                              isOn: model.binding(\.typing.deleteRemovesSwipedWord))
                    .disabled(!typing.allowsSwipe)
                SettingToggle(title: "Ignore more than one finger",
                              detail: "While two or more fingers touch the keys, nothing types, so Zoom gestures don't press keys. Turn off if you type fast with both thumbs.",
                              isOn: model.binding(\.typing.ignoresMultipleFingers))
            } header: {
                Text("How keys type")
            }

            Section {
                Picker("Letter layout", selection: model.binding(\.typing.arrangement)) {
                    ForEach(LetterArrangement.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .frame(minHeight: 44)
                Text(typing.arrangement == .wide
                     ? "Six letters per row, in order from A to Z. Keys are much wider."
                     : typing.arrangement == .custom
                     ? "Your own keys, set up under Customize layout."
                     : "The usual phone layout.")
                    .font(.footnote).foregroundStyle(.secondary)
                NavigationLink(value: Destination.customLayout) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Customize layout")
                        Text("Choose exactly which keys are on the letters, numbers and symbols pages, and where. Changing a page switches Letter layout to Custom.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                }
                Text("Changing the layout moves keys between rows and columns, so styles you set for a row or column may look different. Check your theme afterwards.")
                    .font(.footnote).foregroundStyle(.secondary)
                Picker("Letter labels", selection: model.binding(\.typing.labelCase)) {
                    Text("Always capitals").tag(TypingSettings.LabelCase.alwaysCapitals)
                    Text("Follow the shift key").tag(TypingSettings.LabelCase.followsShift)
                }
                .frame(minHeight: 44)
                SettingToggle(title: "Fix spelling mistakes",
                              detail: "Corrects a word when you finish it. Delete straight after a correction brings back what you typed.",
                              isOn: model.binding(\.typing.autocorrect))
                NavigationLink(value: Destination.myWords) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("My words and names")
                        Text("Teach swipe typing and spelling your own words, and names from your contacts.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                }
                NavigationLink(value: Destination.personalCorrections) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("My typo fixes")
                        Text("Your own list of mistakes and what you meant, such as importing one from a file.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                }
                SettingToggle(title: "Capital letter at the start of a sentence",
                              isOn: model.binding(\.typing.automaticCapitals))
                SettingToggle(title: "Two spaces make a full stop",
                              isOn: model.binding(\.typing.doubleSpacePeriod))
            } header: {
                Text("Letters, capitals and spelling")
            }

            Section {
                SettingSlider(title: "Keyboard height",
                              valueText: "\(Int((typing.heightFraction * 100).rounded())) percent of the screen height",
                              detail: "Up to about half the screen.",
                              value: model.binding(\.typing.heightFraction), range: 0.25...0.5, step: 0.01)
                SettingToggle(title: "Show a bubble above the pressed key",
                              detail: "A big copy of the key appears above it while you press it.",
                              isOn: model.binding(\.typing.showsKeyPopup))
                Text("The size of the bubble, and the space between keys, are set for each theme in the theme editor.")
                    .font(.footnote).foregroundStyle(.secondary)
                SettingToggle(title: "Extra row of numbers",
                              detail: "Adds a number row above the letters.",
                              isOn: model.binding(\.typing.showsNumberRow))
                SettingToggle(title: "Large preview strip",
                              detail: "Shows the current word in large text at the top of the keyboard. Turn it off to save height.",
                              isOn: model.binding(\.typing.showsPreviewStrip))
            } header: {
                Text("Size and layout")
            }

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
            } header: {
                Text("Emoji keyboard")
            } footer: {
                Text("Add Accessible Emoji as a second keyboard in Setup.")
            }

            Section {
                SettingSlider(title: "Wait before delete repeats",
                              valueText: seconds(typing.deleteRepeatDelay),
                              detail: "How long to hold delete before it starts repeating.",
                              value: model.binding(\.typing.deleteRepeatDelay), range: 0.2...1.5, step: 0.05)
                SettingSlider(title: "Time between repeats",
                              valueText: seconds(typing.deleteRepeatInterval),
                              detail: "A smaller number deletes faster.",
                              value: model.binding(\.typing.deleteRepeatInterval), range: 0.03...0.4, step: 0.01)
                SettingSlider(title: "Wait before delete removes whole words",
                              valueText: seconds(typing.deleteFastDelay),
                              detail: "Hold delete this long, counted from when you first touch it, and it switches from one letter at a time to one whole word at a time. Each word is spoken as it goes. Release to stop. Words repeat a little slower than letters, so you can follow them.",
                              value: model.binding(\.typing.deleteFastDelay), range: 1...6, step: 0.25)
            } header: {
                Text("Delete key")
            }

            Section {
                SettingSlider(title: "Hold More to hear the last word",
                              valueText: seconds(typing.speakLastWordDelay),
                              detail: "How long to hold the More key before it says the last word you typed. Letting go afterwards opens nothing.",
                              value: model.binding(\.typing.speakLastWordDelay), range: 0.1...1, step: 0.05)
            } header: {
                Text("More key")
            }

            Section {
                SettingSlider(title: "Hold 123 to open saved text",
                              valueText: seconds(typing.savedTextHoldDelay),
                              detail: "On the letters page, tap 123 for numbers, or hold it this long to open your saved text. Letting go afterwards types nothing. With VoiceOver, use the Saved text action on the 123 key. Holding doesn't work with Type on touch.",
                              value: model.binding(\.typing.savedTextHoldDelay), range: 0.2...1.5, step: 0.05)
            } header: {
                Text("123 key")
            }

            Section {
                SettingToggle(title: "Key click sounds", needsFullAccess: true,
                              isOn: model.binding(\.typing.keySounds))
                SettingToggle(title: "Vibration when you press a key", needsFullAccess: true,
                              isOn: model.binding(\.typing.haptics))
            } header: {
                Text("Feedback")
            } footer: {
                Text("Typing always works without Full Access. Sounds and vibration need it. See Setup.")
            }
        }
        .navigationTitle("Typing")
    }

    private func seconds(_ value: Double) -> String {
        String(format: "%.2f seconds", value)
    }
}
