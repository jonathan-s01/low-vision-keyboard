import KeyboardCore
import SwiftUI

struct TouchAndHoldView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let typing = model.settings.typing
        Form {
            Section {
                SettingToggle(title: "Type when I touch a key",
                              detail: "Keys type as soon as your finger lands, not when it lifts. This turns swipe typing off.",
                              isOn: model.binding(\.typing.typesOnTouch))
                SettingToggle(title: "Ignore more than one finger",
                              detail: "While two or more fingers touch the keys, nothing types, so Zoom gestures don't press keys. Turn off if you type fast with both thumbs.",
                              isOn: model.binding(\.typing.ignoresMultipleFingers))
            } header: {
                Text("Touch")
            }

            Section {
                NavigationLink(value: Destination.tapPractice) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tap practice")
                        Text(typing.tapCorrection.isZero
                             ? "Tap about 40 keys to find out whether you land a little off, and fix it. Helps if you often hit the key next to the one you aim for."
                             : "A correction is on. \(TapPracticeWords.describe(typing.tapCorrection))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44)
                }
                if !typing.tapCorrection.isZero {
                    Button("Turn the tap correction off") { model.edit { $0.typing.tapCorrection = .zero } }
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Tap practice")
            } footer: {
                Text("The keyboard moves where your finger lands back by this much before it decides which key you hit. Swipes have their own correction in Swipe typing.")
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
        }
        .navigationTitle("Touch and hold")
    }
}
