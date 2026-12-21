import KeyboardCore
import SwiftUI

struct SwipeTypingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let typing = model.settings.typing
        Form {
            if typing.typesOnTouch {
                Section {
                    NoticeRow(systemImage: "hand.tap",
                              title: "Swipe typing is off",
                              text: "\"Type when I touch a key\" is on, and it turns swipe typing off. To change it, go back and open Touch and hold.")
                }
            }
            Section {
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
            }
        }
        .navigationTitle("Swipe typing")
    }
}
