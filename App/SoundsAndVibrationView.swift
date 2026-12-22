import KeyboardCore
import SwiftUI

struct SoundsAndVibrationView: View {
    @Environment(AppModel.self) private var model
    @State private var chime = ChimePlayer()

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Key click sounds", needsFullAccess: true,
                              isOn: model.binding(\.typing.keySounds))
                SettingToggle(title: "Vibration when you press a key", needsFullAccess: true,
                              isOn: model.binding(\.typing.haptics))
                SettingToggle(title: "Sound when a word is corrected",
                              detail: "A short tink, different from key clicks, when autocorrect or your own typo fixes change a word. Then you know it was changed, not mistyped. It plays whether key clicks are on or off, and also with the ring switch on silent. With vibration on, you also feel a double tap.",
                              needsFullAccess: true, isOn: model.binding(\.typing.correctionSound))
                if model.settings.typing.correctionSound {
                    let typing = model.settings.typing
                    SettingSlider(title: "Correction sound volume",
                                  valueText: "\(Int((typing.correctionSoundVolume * 100).rounded())) percent",
                                  detail: "Compared with the phone's volume.",
                                  value: model.binding(\.typing.correctionSoundVolume),
                                  range: CorrectionChime.volumeRange, step: 0.05)
                    SettingSlider(title: "Correction sound pitch",
                                  valueText: CorrectionChime.pitchWords(typing.correctionSoundPitch),
                                  value: model.binding(\.typing.correctionSoundPitch),
                                  range: CorrectionChime.pitchRange, step: 1)
                    Button { hear() } label: {
                        Label("Hear the correction sound", systemImage: "play.circle").frame(minHeight: 44)
                    }
                }
            } footer: {
                Text("Typing always works without Full Access. Sounds and vibration need it. See Setup.")
            }
        }
        .navigationTitle("Sounds and vibration")
        // Each change plays the sound, so it can be judged by ear, also with VoiceOver's swipe up and down.
        .onChange(of: model.settings.typing.correctionSoundVolume) { hear() }
        .onChange(of: model.settings.typing.correctionSoundPitch) { hear() }
    }

    private func hear() {
        let typing = model.settings.typing
        chime.play(pitch: typing.correctionSoundPitch, volume: typing.correctionSoundVolume)
    }
}
