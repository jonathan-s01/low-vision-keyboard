import KeyboardCore
import SwiftUI

struct WhatItSaysView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Say each letter as I type it",
                              detail: "Capitals are said as \"cap A\".",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksCharacters))
                SettingToggle(title: "Say each word when I finish it",
                              detail: "Finishing means a space, punctuation or a swipe.",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksWords))
                SettingToggle(title: "Say the letter I delete, in a lower voice",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksDeletedCharacters))
                SettingToggle(title: "Say what is left of the word after a delete",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksRemainingWord))
                SettingToggle(title: "Say the names of emoji and saved text",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksInsertedItems))
            } header: {
                Text("What to say")
            } footer: {
                Text("Speech from the keyboard needs Full Access. See Setup. To keep talking while VoiceOver is on, see VoiceOver.")
            }

            Section {
                ForEach(AlwaysSpeakGroup.allCases, id: \.self) { group in
                    SettingToggle(title: group.title, detail: group.detail, needsFullAccess: true,
                                  isOn: alwaysBinding(group))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Other keys")
                    TextField("For example @ # q", text: model.binding(\.speech.alwaysSpeakExtraKeys))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(minHeight: 44)
                        .accessibilityLabel("Other keys to always say")
                    Text("Type any letters, numbers or symbols. Anything that isn't a key is ignored.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Label("Needs Full Access", systemImage: "key")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Always say these keys")
            } footer: {
                Text("These keys are said as you type them, even when \"Say each letter\" is off. Tapping a key to explore it says it too. Deleting says what was removed.")
            }
        }
        .navigationTitle("What it says")
    }

    private func alwaysBinding(_ group: AlwaysSpeakGroup) -> Binding<Bool> {
        Binding(get: { model.settings.speech.isAlwaysSpeaking(group) },
                set: { on in model.edit { $0.speech.setAlwaysSpeaking(group, on) } })
    }
}
