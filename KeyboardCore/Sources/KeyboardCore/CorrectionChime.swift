import Foundation

/// The short "tink" played when autocorrect changes a word, made as sound data so its pitch can be
/// changed. Volume is set by the player.
public enum CorrectionChime {
    /// Steps up or down from the usual pitch, in semitones.
    public static let pitchRange = -12.0...12.0
    public static let volumeRange = 0.1...1.0
    /// The usual pitch, a high E: bright, and unlike a key click.
    public static let baseFrequency = 1318.5
    public static let sampleRate = 44_100
    public static let duration = 0.16

    public static func frequency(pitch: Double) -> Double {
        let steps = pitch.isFinite ? min(max(pitch, pitchRange.lowerBound), pitchRange.upperBound) : 0
        return baseFrequency * pow(2, steps / 12)
    }

    /// Mono samples from -1 to 1: a quick start, a bell-like overtone and a fast fade.
    public static func samples(pitch: Double) -> [Float] {
        let f = frequency(pitch: pitch)
        let count = Int(Double(sampleRate) * duration)
        return (0..<count).map { i in
            let t = Double(i) / Double(sampleRate)
            let attack = min(t / 0.004, 1)
            let fade = exp(-t * 28)
            let tone = sin(2 * .pi * f * t) * 0.8 + sin(2 * .pi * f * 2.76 * t) * 0.2 * exp(-t * 40)
            return Float(tone * attack * fade * 0.9)
        }
    }

    /// A 16-bit mono WAV file of `samples`, for `AVAudioPlayer(data:)`.
    public static func wav(pitch: Double) -> Data {
        let pcm = samples(pitch: pitch).map { Int16(max(-1, min(1, $0)) * Float(Int16.max)) }
        var data = Data()
        func put<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = pcm.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); put(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); put(UInt32(16)); put(UInt16(1)); put(UInt16(1))
        put(UInt32(sampleRate)); put(UInt32(sampleRate * 2)); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); put(UInt32(bytes))
        for value in pcm { put(value) }
        return data
    }

    /// "Usual pitch", "3 steps higher", "1 step lower".
    public static func pitchWords(_ pitch: Double) -> String {
        let steps = Int(pitch.rounded())
        if steps == 0 { return "Usual pitch" }
        let unit = abs(steps) == 1 ? "step" : "steps"
        return "\(abs(steps)) \(unit) \(steps > 0 ? "higher" : "lower")"
    }
}
