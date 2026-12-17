import AVFoundation
import KeyboardCore
import UIKit

/// Speaks what SpeechPlanner decides. Any failure means silence.
///
/// The audio session stays active for about a second after the last utterance, so other audio
/// doesn't pump up and down while typing. Utterances are counted per speak() call, so ones
/// cancelled by a newer call can't end the session early.
@MainActor
final class SpeechController: NSObject, AVSpeechSynthesizerDelegate {
    static let linger: TimeInterval = 1
    /// With direct touch the person types by listening, so the session stays ready longer and the
    /// next word never waits for it to be switched on again.
    static let directTouchLinger: TimeInterval = 8

    var settings = SpeechSettings()
    /// True while the key surface uses VoiceOver direct touch.
    var directTouch = false

    private var synthesizer: AVSpeechSynthesizer?
    private var currentBatch = 0
    private var remaining = 0
    private var batchOf: [ObjectIdentifier: Int] = [:]
    private var sessionIsActive = false
    private let lingerTimer = HoldTimer()

    var isBusy: Bool { remaining > 0 }

    /// New speech stops whatever is still being said. `force` ignores VoiceOver and the person's
    /// speech switches, for commands such as Read all.
    func speak(_ utterances: [Utterance], force: Bool = false) {
        let allowed = force || SpeechParameters.isAllowed(settings, voiceOverRunning: UIAccessibility.isVoiceOverRunning,
                                                                          directTouch: directTouch)
        let items = utterances.filter { !$0.text.isEmpty }
        guard allowed, !items.isEmpty else { return }
        if UIAccessibility.isVoiceOverRunning {
            announce(items)
            return
        }
        lingerTimer.cancel()
        activateSession()
        let synthesizer = self.synthesizer ?? makeSynthesizer()
        self.synthesizer = synthesizer
        synthesizer.stopSpeaking(at: .immediate)
        currentBatch += 1
        remaining = items.count
        batchOf = batchOf.filter { $0.value == currentBatch }
        for utterance in items {
            let item = AVSpeechUtterance(string: utterance.text)
            item.rate = SpeechParameters.rate(settings)
            item.volume = SpeechParameters.volume(settings)
            item.pitchMultiplier = SpeechParameters.pitch(utterance)
            if let identifier = settings.voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: identifier) {
                item.voice = voice
            }
            batchOf[ObjectIdentifier(item)] = currentBatch
            synthesizer.speak(item)
        }
    }

    /// With VoiceOver on, VoiceOver itself says it, in the person's VoiceOver voice. A second voice
    /// fought VoiceOver: VoiceOver ducked it into the background, and its audio session could leave
    /// VoiceOver quiet afterwards. The new announcement cuts off any older one, like new speech does.
    private func announce(_ items: [Utterance]) {
        stop()
        let text = NSMutableAttributedString()
        for (index, item) in items.enumerated() {
            if index > 0 { text.append(NSAttributedString(string: ", ")) }
            var attributes: [NSAttributedString.Key: Any] = [.accessibilitySpeechQueueAnnouncement: false]
            if item.pitch == .low { attributes[.accessibilitySpeechPitch] = 0.7 }
            text.append(NSAttributedString(string: item.text, attributes: attributes))
        }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    /// Readies the voice and the audio session before the first key, so the first word isn't slow.
    /// Only for VoiceOver direct touch, where the person depends on hearing every word at once.
    func prewarm() {
        // With VoiceOver on, speech goes through VoiceOver, which needs no warming up.
        guard directTouch, !UIAccessibility.isVoiceOverRunning else { return }
        activateSession()
        let synthesizer = self.synthesizer ?? makeSynthesizer()
        self.synthesizer = synthesizer
        let item = AVSpeechUtterance(string: " ")
        item.volume = 0
        if let identifier = settings.voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            item.voice = voice
        }
        synthesizer.speak(item)
        scheduleDeactivate()
    }

    func stopSpeaking() {
        synthesizer?.stopSpeaking(at: .immediate)
        remaining = 0
        scheduleDeactivate()
    }

    func stop() {
        synthesizer?.stopSpeaking(at: .immediate)
        remaining = 0
        lingerTimer.cancel()
        deactivateSession()
    }

    private func makeSynthesizer() -> AVSpeechSynthesizer {
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        return synthesizer
    }

    /// A failure here is fine: we still try to speak.
    private func activateSession() {
        guard !sessionIsActive else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            sessionIsActive = true
        } catch {
            sessionIsActive = false
        }
    }

    private func deactivateSession() {
        guard sessionIsActive else { return }
        sessionIsActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func scheduleDeactivate() {
        lingerTimer.once(after: directTouch ? Self.directTouchLinger : Self.linger) { [weak self] in
            guard let self, remaining == 0 else { return }
            deactivateSession()
        }
    }

    private func ended(_ id: ObjectIdentifier) {
        guard let batch = batchOf.removeValue(forKey: id), batch == currentBatch else { return }
        remaining = max(remaining - 1, 0)
        if remaining == 0 { scheduleDeactivate() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in self?.ended(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in self?.ended(id) }
    }
}
