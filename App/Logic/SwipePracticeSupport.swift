import CoreGraphics
import Foundation
import KeyboardCore

/// Keeps the practice swipes in the app's own container. Not the app group, so the keyboard can't read
/// them, and not in the settings backup. They hold only our fixed practice words, never typed text.
struct SwipePracticeStore {
    let fileURL: URL

    init(fileURL: URL) { self.fileURL = fileURL }

    /// Application Support in the app's own container.
    static func standard() -> SwipePracticeStore? {
        let manager = FileManager.default
        guard let base = try? manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                          appropriateFor: nil, create: true) else { return nil }
        return SwipePracticeStore(fileURL: base.appendingPathComponent("swipe-practice.json"))
    }

    func load() -> [PracticeSwipe] {
        guard let data = try? Data(contentsOf: fileURL),
              let swipes = try? JSONDecoder().decode([PracticeSwipe].self, from: data) else { return [] }
        // Only our own words can be here. Anything else in the file is ignored.
        let allowed = Set(SwipePractice.words)
        return swipes.filter { allowed.contains($0.word) }
    }

    func save(_ swipes: [PracticeSwipe]) throws {
        guard !swipes.isEmpty else { return delete() }
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtection)
        #endif
        try JSONEncoder().encode(swipes).write(to: fileURL, options: options)
        var url = fileURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

enum SwipePracticeWords {
    /// "about a quarter of a key" and so on, for 0 to 0.4.
    static func amount(_ size: Double) -> String {
        switch abs(size) {
        case ..<0.12: "a tiny bit"
        case ..<0.18: "about a sixth of a key"
        case ..<0.23: "about a fifth of a key"
        case ..<0.29: "about a quarter of a key"
        case ..<0.36: "about a third of a key"
        default: "nearly half a key"
        }
    }

    /// Where the person lands, in plain words. Down on screen is positive y.
    static func describe(_ offset: SwipeOffset) -> String {
        let parts = [(offset.y, "low", "high"), (offset.x, "to the right", "to the left")]
            .filter { abs($0.0) >= 0.06 }
            .map { value, positive, negative in "\(amount(value)) \(value > 0 ? positive : negative)" }
        guard !parts.isEmpty else { return "You land close to the middle of the keys." }
        return "You land " + parts.joined(separator: " and ") + "."
    }

    /// True when a correction was on and the new result recommends none, so a fresh run turns it off.
    static func turnsOffEarlierCorrection(earlier: SwipeOffset, recommended: SwipeOffset) -> Bool {
        !earlier.isZero && recommended.isZero
    }

    static func missLine(_ miss: SwipePracticeResult.Miss) -> String {
        guard let found = miss.cameOutAs else { return "\(miss.word) came out as nothing" }
        return "\(miss.word) came out as \(found)"
    }
}
