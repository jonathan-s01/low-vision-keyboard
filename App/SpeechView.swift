import AVFoundation
import KeyboardCore
import SwiftUI

@MainActor
final class SpeechPreviewer {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, settings: SpeechSettings) {
        synthesizer.stopSpeaking(at: .immediate)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = Float(settings.rate)
        utterance.volume = Float(settings.volume)
        if let id = settings.voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: id) {
            utterance.voice = voice
        }
        synthesizer.speak(utterance)
    }
}

struct SpeechView: View {
    @Environment(AppModel.self) private var model
    @State private var previewer = SpeechPreviewer()

    var body: some View {
        let speech = model.settings.speech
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
                SettingToggle(title: "Keep talking when VoiceOver is on",
                              detail: "Off by default, so you don't hear two voices at once.",
                              needsFullAccess: true, isOn: model.binding(\.speech.speaksWhileVoiceOverRuns))
            } header: {
                Text("What to say")
            } footer: {
                Text("Speech from the keyboard needs Full Access. See Setup.")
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

            Section {
                SettingToggle(title: "Direct touch with VoiceOver",
                              detail: "With VoiceOver on, the keyboard gets your touches directly. Slide to hear keys, lift to type. The keyboard says each key itself.",
                              needsFullAccess: true, isOn: model.binding(\.typing.directTouchWithVoiceOver))
            } header: {
                Text("VoiceOver")
            } footer: {
                Text("Off by default. With VoiceOver running, touching the keyboard goes straight to the keys. Slide a finger to hear each key from the keyboard's own voice, and lift to type it. Swipe typing, holding delete and holding space all work as they do with VoiceOver off. VoiceOver stops reading the keys, so the keyboard's own speech needs Full Access. The rotor's Direct Touch may also need to be on. Another way, without this setting: in Settings, Accessibility, VoiceOver, Typing, set Typing Style to Touch Typing. Then you slide to hear keys and lift to type, and VoiceOver keeps reading everything.")
            }

            Section {
                voicePicker(speech)
                SettingSlider(title: "Speed", valueText: rateWords(speech.rate),
                              value: model.binding(\.speech.rate), range: 0.1...0.9, step: 0.05)
                SettingSlider(title: "Volume", valueText: "\(Int((speech.volume * 100).rounded())) percent",
                              value: model.binding(\.speech.volume), range: 0.1...1, step: 0.05)
                Button {
                    previewer.speak("This is how the keyboard will sound.", settings: speech)
                } label: {
                    Label("Hear an example", systemImage: "play.circle").frame(minHeight: 44)
                }
            } header: {
                Text("Voice")
            } footer: {
                Text("The example plays from this app, so it works without Full Access.")
            }
        }
        .navigationTitle("Speech")
    }

    private func alwaysBinding(_ group: AlwaysSpeakGroup) -> Binding<Bool> {
        Binding(get: { model.settings.speech.isAlwaysSpeaking(group) },
                set: { on in model.edit { $0.speech.setAlwaysSpeaking(group, on) } })
    }

    private func rateWords(_ rate: Double) -> String {
        let percent = Int((rate * 100).rounded())
        if abs(rate - 0.5) < 0.03 { return "Normal speed, \(percent) percent" }
        return rate < 0.5 ? "Slower, \(percent) percent" : "Faster, \(percent) percent"
    }

    private func voicePicker(_ speech: SpeechSettings) -> some View {
        let voices = installedVoices(keeping: speech.voiceIdentifier)
        return Picker("Voice", selection: model.binding(\.speech.voiceIdentifier)) {
            Text("The phone's usual voice").tag(String?.none)
            ForEach(voices, id: \.identifier) { voice in
                Text(description(of: voice)).tag(Optional(voice.identifier))
            }
            if let id = speech.voiceIdentifier, !voices.contains(where: { $0.identifier == id }) {
                Text("Saved voice, not installed").tag(Optional(id))
            }
        }
        .pickerStyle(.navigationLink)
        .frame(minHeight: 44)
    }

    /// Voices for the phone's language, plus the saved one.
    private func installedVoices(keeping saved: String?) -> [AVSpeechSynthesisVoice] {
        let language = String(AVSpeechSynthesisVoice.currentLanguageCode().prefix(2))
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(language) || $0.identifier == saved }
            .sorted { $0.name < $1.name }
    }

    private func description(of voice: AVSpeechSynthesisVoice) -> String {
        let language = Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
        switch voice.quality {
        case .premium: return "\(voice.name), \(language), premium"
        case .enhanced: return "\(voice.name), \(language), enhanced"
        default: return "\(voice.name), \(language)"
        }
    }
}
