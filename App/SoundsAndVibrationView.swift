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
            } footer: {
                Text("Typing always works without Full Access. Sounds and vibration need it. See Setup.")
            }
        }
        .navigationTitle("Sounds and vibration")
    }
}
