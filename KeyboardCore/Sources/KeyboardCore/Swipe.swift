import CoreGraphics
import Foundation

public struct SwipeCandidate: Hashable, Sendable {
    public let word: String
    /// Higher is better. Only comparable within one swipe.
    public let score: Double

    public init(word: String, score: Double) {
        self.word = word
        self.score = score
    }
}

/// Turns a finger's path into words. The real decoder arrives separately.
public protocol SwipeDecoding: Sendable {
    /// Best first. Words are lowercase unless they always need capitals, like "I'm".
    /// `keyWidth` is the width of one letter key in the same units as the points.
    func candidates(for path: [CGPoint], letterCenters: [Character: CGPoint], keyWidth: Double,
                    limit: Int) -> [SwipeCandidate]

    /// The same, using the word before this one (as typed, with any punctuation after it) to
    /// favour words that often follow it. Nil, or a word ending a sentence, means no context.
    func candidates(for path: [CGPoint], letterCenters: [Character: CGPoint], keyWidth: Double,
                    limit: Int, previousWord: String?) -> [SwipeCandidate]
}

extension SwipeDecoding {
    public func candidates(for path: [CGPoint], letterCenters: [Character: CGPoint], keyWidth: Double,
                           limit: Int, previousWord: String?) -> [SwipeCandidate] {
        candidates(for: path, letterCenters: letterCenters, keyWidth: keyWidth, limit: limit)
    }
}
