import Foundation
import Testing
@testable import KeyboardCore

struct CorrectionChimeTests {
    @Test func pitchMovesTheToneBySemitones() {
        #expect(abs(CorrectionChime.frequency(pitch: 0) - CorrectionChime.baseFrequency) < 0.001)
        #expect(abs(CorrectionChime.frequency(pitch: 12) - CorrectionChime.baseFrequency * 2) < 0.001)
        #expect(abs(CorrectionChime.frequency(pitch: -12) - CorrectionChime.baseFrequency / 2) < 0.001)
        // Out of range or not a number stays within the slider's range.
        #expect(CorrectionChime.frequency(pitch: 40) == CorrectionChime.frequency(pitch: 12))
        #expect(CorrectionChime.frequency(pitch: .nan) == CorrectionChime.baseFrequency)
    }

    @Test func soundIsShortQuietAtTheEndsAndNeverClips() {
        let samples = CorrectionChime.samples(pitch: 0)
        #expect(samples.count == Int(Double(CorrectionChime.sampleRate) * CorrectionChime.duration))
        #expect(samples.allSatisfy { abs($0) <= 1 })
        #expect(abs(samples[0]) < 0.01)
        #expect(samples.suffix(50).allSatisfy { abs($0) < 0.05 })
        #expect(samples.map { abs($0) }.max()! > 0.3)
    }

    @Test func wavHasAValidHeader() {
        let data = CorrectionChime.wav(pitch: 3)
        #expect(data.prefix(4) == Data("RIFF".utf8))
        #expect(data.count == 44 + CorrectionChime.samples(pitch: 3).count * 2)
    }

    @Test func pitchWords() {
        #expect(CorrectionChime.pitchWords(0) == "Usual pitch")
        #expect(CorrectionChime.pitchWords(1) == "1 step higher")
        #expect(CorrectionChime.pitchWords(-3) == "3 steps lower")
    }
}
