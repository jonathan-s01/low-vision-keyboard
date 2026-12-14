import KeyboardCore
import UIKit

@MainActor
final class KeyElement: UIAccessibilityElement {
    var placed: PlacedKey
    var onActivate: ((PlacedKey) -> Void)?

    init(container: Any, placed: PlacedKey) {
        self.placed = placed
        super.init(accessibilityContainer: container)
    }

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
    }

    weak var controller: TouchController?
    var onLayout: (() -> Void)?

    private let edgeLayer = CAShapeLayer()
    private let trailLayer = CAShapeLayer()
    private var elements: [KeyElement] = []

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

    override var accessibilityElements: [Any]? {
        get { elements }
        set {}
    }

    /// Keeps the same elements while the keys stay put, so VoiceOver's focus isn't lost.
    func setKeys(_ infos: [KeyInfo], onActivate: @escaping (PlacedKey) -> Void) {
        let sameShape = infos.count == elements.count && zip(infos, elements).allSatisfy {
            $0.placed.key.id == $1.placed.key.id && $0.placed.frame == $1.placed.frame
        }
        if !sameShape {
            elements = infos.map { KeyElement(container: self, placed: $0.placed) }
        }
        for (info, element) in zip(infos, elements) {
            element.placed = info.placed
            element.onActivate = onActivate
            element.accessibilityFrameInContainerSpace = info.placed.frame
            element.accessibilityTraits = .keyboardKey
            element.accessibilityValue = info.value
            if info.spellsOut {
                element.accessibilityAttributedLabel = NSAttributedString(
                    string: info.label, attributes: [.accessibilitySpeechSpellOut: true])
            } else {
                element.accessibilityLabel = info.label
            }
        }
    }
}
