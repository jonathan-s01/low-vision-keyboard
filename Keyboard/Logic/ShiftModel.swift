import Foundation

/// Shift and caps lock. A double tap within the window locks it.
struct ShiftModel: Equatable {
    enum Mode: Equatable { case off, on, locked }

    static let doubleTapWindow: TimeInterval = 0.4

    private(set) var mode = Mode.off
    private var isAutomatic = false
    private var lastTap: TimeInterval?

    mutating func tap(at time: TimeInterval) {
        defer { lastTap = time }
        isAutomatic = false
        switch mode {
        case .off:
            mode = .on
        case .on:
            if let lastTap, time - lastTap <= Self.doubleTapWindow {
                mode = .locked
            } else {
                mode = .off
            }
        case .locked:
            mode = .off
        }
    }

    /// Shift the person pressed, as opposed to automatic capitals.
    var isManual: Bool { mode != .off && !isAutomatic }

    /// Call after a letter or a swiped word.
    mutating func typedLetter() {
        if mode == .on { mode = .off }
        isAutomatic = false
    }

    /// Follows the field's rule. A key the person pressed is never overridden.
    mutating func applyAutomatic(_ wantsCapital: Bool) {
        switch mode {
        case .off where wantsCapital:
            mode = .on
            isAutomatic = true
        case .on where !wantsCapital && isAutomatic:
            mode = .off
            isAutomatic = false
        default:
            break
        }
    }

    mutating func clearAutomatic() {
        applyAutomatic(false)
    }

    /// `on` capitalises the first letter, `locked` all of them.
    func cased(_ text: String) -> String { Self.cased(text, mode: mode) }

    static func cased(_ text: String, mode: Mode) -> String {
        switch mode {
        case .off: return text
        case .on: return text.prefix(1).uppercased() + text.dropFirst()
        case .locked: return text.uppercased()
        }
    }
}
