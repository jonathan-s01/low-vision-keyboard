import KeyboardCore
import SwiftUI

struct VoiceOverSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Direct touch with VoiceOver",
                              detail: "With VoiceOver on, the keyboard gets your touches directly. Slide to hear keys, lift to type. VoiceOver says each key, in your VoiceOver voice.",
                              needsFullAccess: true, isOn: model.binding(\.typing.directTouchWithVoiceOver))
            } header: {
                Text("Direct touch")
            } footer: {
                Text("Off by default. With VoiceOver running, touching the keyboard goes straight to the keys. Slide a finger to hear each key, and lift to type it. The keyboard hands each key's name to VoiceOver, so you hear it in your VoiceOver voice, speed and volume. Swipe typing, holding delete and holding space all work as they do with VoiceOver off. VoiceOver stops reading the keys by itself. The rotor's Direct Touch may also need to be on. Another way, without this setting: in Settings, Accessibility, VoiceOver, Typing, set Typing Style to Touch Typing. Then you slide to hear keys and lift to type, and VoiceOver keeps reading everything.")
            }

            Section {
                SettingToggle(title: "Keep talking when VoiceOver is on",
                              detail: "Off by default, so VoiceOver isn't interrupted. When on, what you type is also said through VoiceOver, in your VoiceOver voice.",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksWhileVoiceOverRuns))
            } header: {
                Text("Speaking")
            } footer: {
                Text("What the keyboard says is chosen in What it says. It is only said while VoiceOver runs if this is on, or if Direct touch is on.")
            }
        }
        .navigationTitle("VoiceOver")
    }
}
