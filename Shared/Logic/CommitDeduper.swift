import Foundation

/// VoiceOver may type a key two ways: by calling the key's accessibility activate, or by sending touches at
/// its activation point. Whichever it uses, the key must type once. If the same key arrives from both
/// sources within a moment, the second is dropped. The same source twice (a real double tap) always types.
struct CommitDeduper {
    enum Source: Equatable { case touch, accessibility }

    /// Shorter than the quickest real double tap on one key, longer than VoiceOver's own two calls.
    static let window = 0.25

    private var last: (id: String, source: Source, time: TimeInterval)?

    mutating func shouldCommit(id: String, source: Source, at time: TimeInterval) -> Bool {
        if let last, last.source != source, last.id == id, time - last.time >= 0, time - last.time < Self.window {
            return false
        }
        last = (id, source, time)
        return true
    }
}
