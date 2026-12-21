import KeyboardCore
import SwiftUI

struct SizeAndLayoutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let typing = model.settings.typing
        Form {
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
            } header: {
                Text("Letters")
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
                Text("Size")
            }
        }
        .navigationTitle("Size and layout")
    }
}
