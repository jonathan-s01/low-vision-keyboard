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
                link(.myWords, "My words and names",
                     "Teach swipe typing and spelling your own words, and names from your contacts.")
                link(.personalCorrections, "My typo fixes",
                     "Your own list of mistakes and what you meant. You can import one from a file.")
            } header: {
                Text("Spelling")
            }

            Section {
                SettingToggle(title: "Capital letter at the start of a sentence",
                              isOn: model.binding(\.typing.automaticCapitals))
                SettingToggle(title: "Two spaces make a full stop",
                              isOn: model.binding(\.typing.doubleSpacePeriod))
            } header: {
                Text("Capitals and full stops")
            }
        }
        .navigationTitle("Spelling and capitals")
    }

    private func link(_ destination: Destination, _ title: String, _ detail: String) -> some View {
        NavigationLink(value: destination) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(minHeight: 44)
        }
    }
}
