import Foundation

/// Fixes likely typing mistakes in one finished word. It only looks one mistake away, so it
/// stays quick and rarely changes something the person meant.
public struct Autocorrector: Sendable {
    /// - Parameter words: each word with the natural log of its count. Words are lowercase
    ///   unless they always have capitals, such as "I" and "I'm".
    public init(words: [(word: String, logCount: Double)]) {
        fatalError("not implemented")
    }

    /// The word to use instead of `typed`, or nil to leave it alone.
    /// - Parameter neighbors: the letters next to each letter on the keyboard, all lowercase.
    public func correction(for typed: String, neighbors: [Character: Set<Character>]) -> String? {
        fatalError("not implemented")
    }
}
