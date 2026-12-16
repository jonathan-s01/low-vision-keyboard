import KeyboardCore
import UIKit

/// One key as a real view, so UIKit works out its screen frame itself. Building frames by hand with
/// `accessibilityFrameInContainerSpace` was unreliable inside a keyboard extension: VoiceOver
/// read the wrong key, and the bottom rows could not be reached. The view never takes touches,
/// so the surface still receives all of them.
@MainActor
final class KeyAccessibilityView: UIView {
    var placed: PlacedKey
    var onActivate: ((PlacedKey) -> Void)?

    init(placed: PlacedKey) {
        self.placed = placed
        super.init(frame: placed.frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// A double tap, or VoiceOver's typing styles (Touch Typing, Direct Touch Typing) lifting on this key.
    /// It types by exactly the path a tap uses. The activation point is the middle of the key (the default), so
    /// if VoiceOver sends a touch there instead, the key view takes no touches and the surface receives it,
    /// so it types the same key.
    override func accessibilityActivate() -> Bool {
        onActivate?(placed)
        return true
    }
}

/// Sits over the key grid. It receives the touches, draws the swipe trail and exposes the keys to VoiceOver.
@MainActor
final class TouchSurfaceView: UIView {
    struct KeyInfo {
        let placed: PlacedKey
        let label: String
        let value: String?
        let spellsOut: Bool
        /// Adds the "Speak last word" action, the VoiceOver way of holding the More key.
        var offersLastWord = false
        /// Adds the "Saved text" action, the VoiceOver way of holding 123 on the letters page.
        var offersSavedText = false
    }

    weak var controller: TouchController?
    var onLayout: (() -> Void)?

    private let edgeLayer = CAShapeLayer()
    private let trailLayer = CAShapeLayer()
    private var elements: [KeyAccessibilityView] = []
    private var directTouch = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        for layer in [edgeLayer, trailLayer] {
            layer.fillColor = nil
            layer.lineCap = .round
            layer.lineJoin = .round
            self.layer.addSublayer(layer)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        controller?.began(touches, event: event, in: self)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        controller?.moved(touches, event: event, in: self)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        controller?.ended(touches, event: event, in: self)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        controller?.cancelled(touches, event: event, in: self)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }

    // MARK: Trail

    func showTrail(_ points: [CGPoint], width: CGFloat, color: UIColor, edge: UIColor) {
        guard width > 0, points.count > 1 else { return hideTrail() }
        let path = UIBezierPath()
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeLayer.path = path.cgPath
        edgeLayer.lineWidth = width + 6
        edgeLayer.strokeColor = edge.cgColor
        trailLayer.path = path.cgPath
        trailLayer.lineWidth = width
        trailLayer.strokeColor = color.cgColor
        CATransaction.commit()
    }

    func hideTrail() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeLayer.path = nil
        trailLayer.path = nil
        CATransaction.commit()
    }

    // MARK: VoiceOver

    /// With direct touch, VoiceOver passes touches straight to the keyboard, as if it were off.
    ///
    /// UIKit only honours `.allowsDirectInteraction` on the element VoiceOver actually focuses and
    /// hit-tests, and VoiceOver treats an element as a leaf. So the surface becomes the one element
    /// covering every key, and the per-key views are hidden so they can't be found underneath it. The
    /// trait stands alone: `.keyboardKey` would make VoiceOver treat it as a key with its own typing
    /// style. `silentOnTouch` stops VoiceOver speaking "Keyboard" on every touch, because the
    /// keyboard's own speech names the keys. Without direct touch everything is exactly as before.
    func setDirectTouch(_ on: Bool) {
        guard on != directTouch else { return }
        directTouch = on
        isAccessibilityElement = on
        accessibilityLabel = on ? "Keyboard" : nil
        accessibilityHint = on ? "Touch and slide to hear keys, lift to type" : nil
        accessibilityTraits = on ? .allowsDirectInteraction : []
        accessibilityDirectTouchOptions = on ? .silentOnTouch : []
        accessibilityElements = on ? nil : elements
        elements.forEach { $0.isHidden = on }
        // VoiceOver keeps the tree it already read until told it changed.
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    /// Keeps the same views while the keys stay the same, so VoiceOver's focus isn't lost.
    /// Each view covers its key and half the gap around it, so no touch lands between keys.
    func setKeys(_ infos: [KeyInfo], spacing: CGFloat = 0, onActivate: @escaping (PlacedKey) -> Void,
                 onSpeakLastWord: @escaping @MainActor @Sendable () -> Void = {},
                 onOpenSavedText: @escaping @MainActor @Sendable () -> Void = {}) {
        let sameKeys = infos.count == elements.count && zip(infos, elements).allSatisfy {
            $0.placed.key.id == $1.placed.key.id
        }
        if !sameKeys {
            elements.forEach { $0.removeFromSuperview() }
            elements = infos.map { KeyAccessibilityView(placed: $0.placed) }
            elements.forEach(addSubview)
            elements.forEach { $0.isHidden = directTouch }
            if !directTouch { accessibilityElements = elements }
        }
        // With direct touch the per-key views are hidden and VoiceOver never reads them, so there is
        // nothing to update. Touching them on every edit only makes VoiceOver rebuild its tree.
        if directTouch && sameKeys { return }
        let outset = max(spacing, 0) / 2
        for (info, element) in zip(infos, elements) {
            element.placed = info.placed
            element.onActivate = onActivate
            element.frame = info.placed.frame.insetBy(dx: -outset, dy: -outset)
            element.accessibilityValue = info.value
            // iOS may run the action off the main thread, so the closure only hops to the main actor.
            var actions: [UIAccessibilityCustomAction] = []
            if info.offersLastWord {
                actions.append(UIAccessibilityCustomAction(name: "Speak last word", actionHandler: { @Sendable _ in
                    Task { @MainActor in onSpeakLastWord() }
                    return true
                }))
            }
            if info.offersSavedText {
                actions.append(UIAccessibilityCustomAction(name: "Saved text", actionHandler: { @Sendable _ in
                    Task { @MainActor in onOpenSavedText() }
                    return true
                }))
            }
            element.accessibilityCustomActions = actions.isEmpty ? nil : actions
            if info.spellsOut {
                element.accessibilityAttributedLabel = NSAttributedString(
                    string: info.label, attributes: [.accessibilitySpeechSpellOut: true])
            } else {
                element.accessibilityLabel = info.label
            }
        }
    }
}
