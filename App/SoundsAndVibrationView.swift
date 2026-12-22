import KeyboardCore
import SwiftUI

struct SoundsAndVibrationView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Key click sounds", needsFullAccess: true,
                              isOn: model.binding(\.typing.keySounds))
                SettingToggle(title: "Vibration when you press a key", needsFullAccess: true,
                              isOn: model.binding(\.typing.haptics))
                SettingToggle(title: "Sound when a word is corrected",
                              detail: "A short tink, different from key clicks, when autocorrect or your own typo fixes change a word. Then you know it was changed, not mistyped. With vibration on, you also feel a double tap.",
                              needsFullAccess: true, isOn: model.binding(\.typing.correctionSound))
            } footer: {
                Text("Typing always works without Full Access. Sounds and vibration need it. See Setup.")
            }
        }
        .navigationTitle("Sounds and vibration")
    }
}
