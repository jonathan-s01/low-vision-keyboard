import KeyboardCore
import UIKit

@MainActor
protocol TouchControllerDelegate: AnyObject {
    /// `focus` is the key under the finger, even while swiping. `popup` is only for plain presses.
    func touchPressed(_ keyIDs: Set<String>, focus: PlacedKey?, popup: PlacedKey?)
    /// The finger rested on a key or slid to a new one while exploring.
    func touchAnnounce(_ key: PlacedKey)
    func touchCommit(_ key: PlacedKey)
    func touchRepeatDelete(_ tick: RepeatTick)
    /// `times` has one value per point, in seconds.
    func touchSwipe(_ points: [CGPoint], times: [TimeInterval], finished: Bool)
    func touchSwipeCancelled()
    func touchCursorBegan()
    func touchCursorMoved(by offset: Int)
    func touchChoices(for key: PlacedKey)
    func touchChoiceMoved(to point: CGPoint)
    func touchChoiceLifted(at point: CGPoint)
    func touchChoiceCancelled()
    func touchGlobe(from view: UIView, event: UIEvent)
    /// A hold on the More key: say the last word. Letting go afterwards opens nothing.
    func touchSpeakLastWord()
    /// A hold on the 123 key of the letters page: open the saved text page.
    func touchOpenSavedText()
}

/// Turns raw touches into typing, exploring, swiping, accents and cursor moves.
///
/// A finger that moves more than half a key at once on a letter swipes. A finger that rests for
/// `restDelay` explores: the key under it is spoken and lifting types it. Holds (accents, cursor,
/// delete repeat) start after the rest delay, so resting always comes first.
@MainActor
final class TouchController {
    @MainActor
    private final class Session {
        enum Mode { case pending, exploring, swiping, cursor, choosing, committed, globe, held }

        var mode = Mode.pending
        let start: CGPoint
        let startKey: PlacedKey
        var key: PlacedKey?
        var location: CGPoint
        var points: [CGPoint]
        var times: [TimeInterval]
        var visitedLetters: Set<String> = []
        var didRepeat = false
        var keepsPressed = false
        var cursorAnchor: CGFloat = 0
        let rest = HoldTimer()
        let hold = HoldTimer()
        let repeater = DeleteRepeater()

        init(start: CGPoint, key: PlacedKey, time: TimeInterval) {
            self.start = start
            startKey = key
            self.key = key
            location = start
            points = [start]
            times = [time]
        }
    }

    weak var delegate: TouchControllerDelegate?
    var policy = TouchPolicy(TypingSettings())
    /// Off for the small search keyboard, where holds would only get in the way.
    var usesAccentsAndCursor = true
    /// True only on the letters page, where holding 123 opens saved text.
    var holdOpensSavedText = false
    var geometryProvider: () -> KeyboardGeometry = { KeyboardGeometry(layout: .letters, size: .zero, spacing: 0) }

    private var deduper = CommitDeduper()
    private var sessions: [ObjectIdentifier: Session] = [:]
    private var order: [ObjectIdentifier] = []
    /// Set when a second finger lands, so a Zoom gesture or a resting hand types nothing. Cleared once
    /// every finger has lifted.
    private var ignoringFingers = false

    private var geometry: KeyboardGeometry { geometryProvider() }

    /// The key a touch hits for this person, with their tap correction taken off. Every part of the keyboard
    /// that asks which key is under a finger (the key shown pressed, the bubble, what VoiceOver reads, what
    /// lifting types) goes through here, so they always agree.
    private func keyUnder(_ point: CGPoint) -> PlacedKey? {
        geometry.key(at: point, correctedBy: policy.tapCorrection)
    }

    // MARK: Events

    func began(_ touches: Set<UITouch>, event: UIEvent?, in view: UIView) {
        // This is the only finger down, so the lift that should have ended ignoring never reached us.
        if ignoringFingers, Self.fingersDown(event, fallback: touches) == 1 { ignoringFingers = false }
        if policy.ignoresMultipleFingers, ignoringFingers || Self.fingersDown(event, fallback: touches) > 1 {
            if !ignoringFingers {
                cancelAll()
                ignoringFingers = true
            }
            return
        }
        for touch in touches {
            let point = touch.location(in: view)
            guard let key = keyUnder(point) else { continue }
            commitOthers()
            let session = Session(start: point, key: key, time: touch.timestamp)
            let id = ObjectIdentifier(touch)
            sessions[id] = session
            order.append(id)
            if key.key.action == .nextKeyboard {
                session.mode = .globe
                if let event { delegate?.touchGlobe(from: view, event: event) }
            } else if policy.typesOnTouch {
                session.mode = .committed
                session.keepsPressed = true
                commit(key, from: .touch)
                if key.key.action == .backspace {
                    session.hold.once(after: policy.deleteRepeatDelay) { [weak self] in self?.holdFired(session) }
                }
            } else {
                if TouchRules.isLetter(key.key) { session.visitedLetters.insert(key.key.id) }
                session.rest.once(after: policy.restDelay) { [weak self] in self?.restFired(session) }
                armHold(session)
            }
        }
        publishPressed()
    }

    func moved(_ touches: Set<UITouch>, event: UIEvent?, in view: UIView) {
        guard !ignoringFingers else { return }
        for touch in touches {
            guard let session = sessions[ObjectIdentifier(touch)] else { continue }
            let point = touch.location(in: view)
            session.location = point
            switch session.mode {
            case .pending:
                if policy.allowsSwipe, TouchRules.isLetter(session.startKey.key),
                   TouchRules.movedFar(from: session.start, to: point, keyWidth: geometry.letterKeyWidth) {
                    beginSwipe(session, at: point, time: touch.timestamp)
                } else {
                    updateKey(session, at: point, announce: false)
                }
            case .exploring:
                updateKey(session, at: point, announce: true)
            case .swiping:
                // iOS samples touches faster than it reports them. The extra points give a truer path.
                let samples = event?.coalescedTouches(for: touch) ?? []
                for sample in samples.isEmpty ? [touch] : samples {
                    session.points.append(sample.location(in: view))
                    session.times.append(sample.timestamp)
                }
                if let key = keyUnder(point), TouchRules.isLetter(key.key) {
                    session.visitedLetters.insert(key.key.id)
                }
                delegate?.touchSwipe(session.points, times: session.times, finished: false)
            case .cursor:
                let step = TouchRules.cursorStepWidth(keyWidth: geometry.letterKeyWidth)
                let steps = Int((point.x - session.cursorAnchor) / step)
                if steps != 0 {
                    session.cursorAnchor += CGFloat(steps) * step
                    delegate?.touchCursorMoved(by: steps)
                }
            case .choosing:
                delegate?.touchChoiceMoved(to: point)
            case .globe:
                if let event { delegate?.touchGlobe(from: view, event: event) }
            case .committed, .held:
                break
            }
        }
        publishPressed()
    }

    func ended(_ touches: Set<UITouch>, event: UIEvent?, in view: UIView) {
        if ignoringFingers { return releaseIgnoredFingers(event) }
        for touch in touches {
            let id = ObjectIdentifier(touch)
            guard let session = sessions[id] else { continue }
            let point = touch.location(in: view)
            stop(session)
            remove(id)
            switch session.mode {
            case .pending, .exploring:
                if !session.didRepeat, let key = keyUnder(point) { commit(key, from: .touch) }
            case .swiping:
                session.points.append(point)
                session.times.append(touch.timestamp)
                if TouchRules.isTapLike(visitedLetterKeys: session.visitedLetters.count) {
                    delegate?.touchSwipeCancelled()
                    if let key = keyUnder(point) { commit(key, from: .touch) }
                } else {
                    delegate?.touchSwipe(session.points, times: session.times, finished: true)
                }
            case .choosing:
                delegate?.touchChoiceLifted(at: point)
            case .globe:
                if let event { delegate?.touchGlobe(from: view, event: event) }
            case .cursor, .committed, .held:
                break
            }
        }
        publishPressed()
    }

    func cancelled(_ touches: Set<UITouch>, event: UIEvent?, in view: UIView) {
        if ignoringFingers { return releaseIgnoredFingers(event) }
        for touch in touches {
            let id = ObjectIdentifier(touch)
            guard let session = sessions[id] else { continue }
            finishCancelled(session, event: event, view: view)
            remove(id)
        }
        publishPressed()
    }

    /// Fingers still on the glass. The event knows every touch, including ones off the keys.
    private static func fingersDown(_ event: UIEvent?, fallback: Set<UITouch>) -> Int {
        guard let all = event?.allTouches else { return fallback.count }
        return all.filter { $0.phase != .ended && $0.phase != .cancelled }.count
    }

    private func releaseIgnoredFingers(_ event: UIEvent?) {
        if Self.fingersDown(event, fallback: []) == 0 { ignoringFingers = false }
    }

    /// For when the keyboard disappears or the page changes.
    func cancelAll() {
        for session in sessions.values { finishCancelled(session, event: nil, view: nil) }
        sessions = [:]
        order = []
        publishPressed()
    }

    // MARK: Accessibility

    /// VoiceOver activated a key (a double tap, or typing on lift with a typing style). It types by the
    /// same path as a tap, and is dropped if the same key was just typed by a touch.
    func accessibilityActivated(_ key: PlacedKey) {
        commit(key, from: .accessibility)
    }

    private func commit(_ key: PlacedKey, from source: CommitDeduper.Source) {
        guard deduper.shouldCommit(id: key.key.id, source: source, at: CACurrentMediaTime()) else { return }
        delegate?.touchCommit(key)
    }

    // MARK: Pieces

    private func finishCancelled(_ session: Session, event: UIEvent?, view: UIView?) {
        stop(session)
        switch session.mode {
        case .swiping: delegate?.touchSwipeCancelled()
        case .choosing: delegate?.touchChoiceCancelled()
        case .globe:
            if let event, let view { delegate?.touchGlobe(from: view, event: event) }
        default: break
        }
    }

    private func stop(_ session: Session) {
        session.rest.cancel()
        session.hold.cancel()
        session.repeater.stop()
    }

    private func remove(_ id: ObjectIdentifier) {
        sessions[id] = nil
        order.removeAll { $0 == id }
    }

    /// A second touch types what the first finger is on.
    private func commitOthers() {
        for session in sessions.values where session.mode == .pending || session.mode == .exploring {
            if let key = session.key, !session.didRepeat { commit(key, from: .touch) }
            stop(session)
            session.mode = .committed
        }
    }

    private func beginSwipe(_ session: Session, at point: CGPoint, time: TimeInterval) {
        stop(session)
        session.mode = .swiping
        session.key = nil
        session.points.append(point)
        session.times.append(time)
        if let key = keyUnder(point), TouchRules.isLetter(key.key) {
            session.visitedLetters.insert(key.key.id)
        }
        delegate?.touchSwipe(session.points, times: session.times, finished: false)
    }

    private func updateKey(_ session: Session, at point: CGPoint, announce: Bool) {
        let newKey = keyUnder(point)
        guard newKey?.key.id != session.key?.key.id else { return }
        session.key = newKey
        armHold(session)
        if announce, let newKey { delegate?.touchAnnounce(newKey) }
    }

    private func restFired(_ session: Session) {
        guard session.mode == .pending else { return }
        session.mode = .exploring
        if let key = session.key { delegate?.touchAnnounce(key) }
    }

    private func armHold(_ session: Session) {
        session.hold.cancel()
        guard session.mode == .pending || session.mode == .exploring, let key = session.key else { return }
        let delay: Double
        switch key.key.action {
        case .backspace:
            delay = policy.deleteHoldDelay
        case .page(.tools):
            delay = policy.speakLastWordDelay
        case .page(.numbers) where holdOpensSavedText:
            delay = policy.savedTextHoldDelay
        case .space where usesAccentsAndCursor:
            delay = policy.cursorDelay
        case .character where usesAccentsAndCursor && TouchRules.isLetter(key.key) && !accentChoices(for: key).isEmpty:
            delay = policy.accentDelay
        default:
            return
        }
        session.hold.once(after: delay) { [weak self] in self?.holdFired(session) }
    }

    private func accentChoices(for key: PlacedKey) -> [String] {
        guard case .character(let text) = key.key.action else { return [] }
        return Accents.choices(for: text)
    }

    private func holdFired(_ session: Session) {
        if session.mode == .committed, session.startKey.key.action == .backspace {
            startRepeat(session)
            return
        }
        guard session.mode == .pending || session.mode == .exploring, let key = session.key else { return }
        switch key.key.action {
        case .backspace:
            startRepeat(session)
        case .page(.tools):
            session.mode = .held
            session.rest.cancel()
            delegate?.touchSpeakLastWord()
        case .page(.numbers) where holdOpensSavedText:
            session.mode = .held
            session.rest.cancel()
            delegate?.touchOpenSavedText()
        case .space:
            session.mode = .cursor
            session.cursorAnchor = session.location.x
            session.rest.cancel()
            delegate?.touchCursorBegan()
        default:
            session.mode = .choosing
            session.rest.cancel()
            delegate?.touchChoices(for: key)
        }
    }

    private func startRepeat(_ session: Session) {
        session.didRepeat = true
        session.repeater.start(policy: policy, usesWords: true) { [weak self] tick in
            self?.delegate?.touchRepeatDelete(tick)
        }
    }

    /// The text ran out. Fingers stay down, but nothing repeats, and lifting types nothing.
    func stopRepeating() {
        for session in sessions.values { session.repeater.stop() }
    }

    private func publishPressed() {
        var ids: Set<String> = []
        var focus: PlacedKey?
        var popup: PlacedKey?
        for id in order {
            guard let session = sessions[id] else { continue }
            let shows: Bool
            switch session.mode {
            case .pending, .exploring, .cursor, .held: shows = true
            case .committed: shows = session.keepsPressed
            default: shows = false
            }
            if shows, let key = session.key {
                ids.insert(key.key.id)
                focus = key
                popup = session.mode == .cursor || session.mode == .held ? nil : key
            } else if session.mode == .swiping, let key = keyUnder(session.location) {
                focus = key
                popup = nil
            }
        }
        delegate?.touchPressed(ids, focus: focus, popup: popup)
    }
}
