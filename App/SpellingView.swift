import KeyboardCore
import SwiftUI

struct SpellingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Fix spelling mistakes",
                              detail: "Corrects a word when you finish it. Delete straight after a correction brings back what you typed.",
                              isOn: model.binding(\.typing.autocorrect))
                SettingToggle(title: "Capital letter at the start of a sentence",
                              isOn: model.binding(\.typing.automaticCapitals))
                SettingToggle(title: "Two spaces make a full stop",
                              isOn: model.binding(\.typing.doubleSpacePeriod))
            }
        }
        .navigationTitle("Spelling and capitals")
    }
}
