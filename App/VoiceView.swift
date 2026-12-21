import AVFoundation
import KeyboardCore
import SwiftUI

@MainActor
final class SpeechPreviewer: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, settings: SpeechSettings) {
        synthesizer.stopSpeaking(at: .immediate)
        let session = AVAudioSession.sharedInstance()
        // Other audio gets quieter while the example plays, and comes back when it ends.
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = Float(settings.rate)
        utterance.volume = Float(settings.volume)
        if let id = settings.voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: id) {
            utterance.voice = voice
        }
        synthesizer.speak(utterance)
    }

    /// Stops the example, if it is playing, and lets other audio carry on at full volume.
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        release()
    }

    private func release() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        // A new example cancels the old one first. Only let go when nothing is playing.
        Task { @MainActor in if !self.synthesizer.isSpeaking { self.release() } }
    }
}

struct VoiceView: View {
    @Environment(AppModel.self) private var model
    @State private var previewer = SpeechPreviewer()

    var body: some View {
        let speech = model.settings.speech
        Form {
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
            } footer: {
                Text("The example plays from this app, so it works without Full Access. While VoiceOver is on, the keyboard speaks through VoiceOver, so VoiceOver's own voice, speed and volume are used instead of these.")
            }
        }
        .navigationTitle("Voice")
        .onDisappear { previewer.stop() }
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
