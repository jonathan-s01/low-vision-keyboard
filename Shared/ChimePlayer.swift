import AVFoundation
import KeyboardCore

/// Plays the correction chime at the chosen pitch and volume. Used by the keyboard and by the app's
/// "Hear it" button.
@MainActor
final class ChimePlayer {
    private var player: AVAudioPlayer?
    private var madePitch: Double?

    func play(pitch: Double, volume: Double) {
        if madePitch != pitch || player == nil {
            player = try? AVAudioPlayer(data: CorrectionChime.wav(pitch: pitch))
            player?.prepareToPlay()
            madePitch = pitch
        }
        guard let player else { return }
        let session = AVAudioSession.sharedInstance()
        // Playback, so it is heard with the ring switch on silent, unlike the key clicks. Speech may
        // already have the sound going, so it is left alone. Otherwise the chime mixes in with whatever
        // else is playing, and doesn't stop it.
        if session.category != .playback {
            try? session.setCategory(.playback, options: [.mixWithOthers])
            try? session.setActive(true)
        }
        player.volume = Float(min(max(volume, CorrectionChime.volumeRange.lowerBound), CorrectionChime.volumeRange.upperBound))
        player.currentTime = 0
        player.play()
    }
}
