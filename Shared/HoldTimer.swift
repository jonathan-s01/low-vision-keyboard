import Foundation

/// One timer that can fire once or repeat. Cancelling is always safe.
@MainActor
final class HoldTimer {
    nonisolated(unsafe) private var timer: Timer?

    var isRunning: Bool { timer != nil }

    func once(after delay: TimeInterval, _ handler: @escaping @MainActor () -> Void) {
        cancel()
        start(delay: delay, interval: nil, handler)
    }

    func every(_ interval: TimeInterval, _ handler: @escaping @MainActor () -> Void) {
        cancel()
        start(delay: interval, interval: interval, handler)
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
    }

    private func start(delay: TimeInterval, interval: TimeInterval?,
                       _ handler: @escaping @MainActor () -> Void) {
        let repeats = interval != nil
        let timer = Timer(fire: Date(timeIntervalSinceNow: delay), interval: interval ?? 0,
                          repeats: repeats) { [weak self] _ in
            MainActor.assumeIsolated {
                if !repeats { self?.timer = nil }
                handler()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }
}
