import CoreGraphics
import Foundation
import KeyboardCore

/// Keeps the practice taps in the app's own container. Not the app group, so the keyboard can't read
/// them, and not in the settings backup. They hold only where fingers landed for our fixed practice keys,
/// never typed text.
struct TapPracticeStore {
    let fileURL: URL

    init(fileURL: URL) { self.fileURL = fileURL }

    /// Application Support in the app's own container.
    static func standard() -> TapPracticeStore? {
        let manager = FileManager.default
        guard let base = try? manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                          appropriateFor: nil, create: true) else { return nil }
        return TapPracticeStore(fileURL: base.appendingPathComponent("tap-practice.json"))
    }

    func load() -> TapPracticeData {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode(TapPracticeData.self, from: data) else { return TapPracticeData() }
        // Only our own targets can be here. Anything else in the file is ignored.
        let allowed = Set(TapPractice.targets.map { "\($0.page.rawValue)/\($0.keyID)" })
        let pages = Set(TapPractice.targets.map { $0.page.rawValue })
        return TapPracticeData(grids: saved.grids.filter { pages.contains($0.page) },
                               taps: saved.taps.filter { allowed.contains("\($0.page)/\($0.key)") })
    }

    func save(_ data: TapPracticeData) throws {
        guard !data.isEmpty else { return delete() }
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtection)
        #endif
        try JSONEncoder().encode(data).write(to: fileURL, options: options)
        var url = fileURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

enum TapPracticeWords {
    /// Which of the practice keys this person's layouts have. A custom layout may leave some out.
    static func available(in layouts: [KeyboardPage: KeyboardLayout]) -> [TapTarget] {
        TapPractice.targets.filter { target in
            layouts[target.page]?.rows.joined().contains { $0.id == target.keyID } == true
        }
    }

    /// "to the right", "a tiny bit low" and so on. Nil when it is too small to mention.
    static func sideways(_ x: Double) -> String? {
        abs(x) < 0.06 ? nil : "\(SwipePracticeWords.amount(x)) \(x > 0 ? "to the right" : "to the left")"
    }

    static func vertical(_ y: Double) -> String? {
        abs(y) < 0.06 ? nil : "\(SwipePracticeWords.amount(y)) \(y > 0 ? "low" : "high")"
    }

    /// Where the person lands overall, in plain words.
    static func describe(_ offset: SwipeOffset) -> String {
        SwipePracticeWords.describe(offset)
    }

    static let thirdNames = ["Left third", "Middle third", "Right third"]
    static let bandNames = ["Top row", "Second row", "Third row", "Bottom row"]

    /// One line for each third of the keyboard and each row, so a person can see whether they differ.
    static func areaLines(_ result: TapPracticeResult) -> [String] {
        var lines: [String] = []
        for (name, offset) in zip(thirdNames, result.thirds) {
            guard let offset else { lines.append("\(name): too few taps to say."); continue }
            lines.append("\(name): \(sideways(offset.x).map { "you land \($0)." } ?? "you land close to the middle.")")
        }
        for (name, offset) in zip(bandNames, result.bands) {
            guard let offset else { lines.append("\(name): too few taps to say."); continue }
            lines.append("\(name): \(vertical(offset.y).map { "you land \($0)." } ?? "you land close to the middle.")")
        }
        return lines
    }

    /// What the correction does, for the settings row and the result page.
    static func describe(_ correction: TapCorrection) -> String {
        let fixed = correction.clamped
        if correction.isUniform {
            let parts = [vertical(fixed.y[0]), sideways(fixed.x[0])].compactMap { $0 }
            return parts.isEmpty ? "No correction." : "Taps are moved back by " + parts.joined(separator: " and ") + "."
        }
        return "Taps are moved back by a different amount in different parts of the keyboard."
    }

    static func missLine(_ miss: TapPracticeResult.Miss) -> String {
        guard let hit = miss.hit else { return "You aimed for \(miss.aimedAt) and hit no key" }
        return "You aimed for \(miss.aimedAt) and hit \(hit)"
    }

    static func mistakeLine(label: String, count: Int) -> String {
        "\(label), \(count) times"
    }

    /// True when a correction was on and the new result recommends none, so a fresh run turns it off.
    static func turnsOffEarlierCorrection(earlier: TapCorrection, recommended: TapCorrection) -> Bool {
        !earlier.isZero && recommended.isZero
    }

    /// What is said and shown for a key to tap. Symbols get their spoken name, letters just the letter.
    static func prompt(label: String, spoken: String, page: KeyboardPage) -> String {
        let name = label.count == 1 && label.first?.isLetter == true ? label.uppercased() : spoken
        switch page {
        case .numbers: return "Tap \(name), on the numbers page"
        case .symbols: return "Tap \(name), on the symbols page"
        default: return "Tap \(name)"
        }
    }
}
