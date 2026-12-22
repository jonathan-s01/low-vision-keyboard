import KeyboardCore
import KeyboardUI
import SwiftUI
import UIKit

/// One finished swipe, in the key grid's own points.
struct PracticeCapture {
    var points: [CGPoint]
    var times: [Double]
    var letterCenters: [Character: CGPoint]
    /// Letter key width plus the gap, as the real keyboard gives the decoder.
    var keyPitch: Double
}

/// One finished tap: where the finger landed, in points inside the grid, and the grid it landed on.
struct TapCapture {
    var point: CGPoint
    var grid: TapGrid
}

enum PracticeProblem {
    case severalFingers
    case tooShort
    /// A tap that slid more than about half a key.
    case slid
    /// A tap above the keys, on the strip's room.
    case offTheKeys
}

/// Claims every touch the moment it lands, so no gesture around the keyboard (swiping back to the last
/// screen, scrolling) can take a swipe over. The view still gets the touches as usual.
private final class TouchClaimer: UIGestureRecognizer {
    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { true }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .possible { state = .began }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .began || state == .changed { state = .changed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { finish(event, as: .ended) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { finish(event, as: .cancelled) }

    private func finish(_ event: UIEvent, as end: State) {
        let down = event.touches(for: self)?.contains { $0.phase != .ended && $0.phase != .cancelled } ?? false
        if !down, state == .began || state == .changed { state = end }
    }
}

/// The real keyboard's letters page, drawn by the same grid, with a touch layer that records one swipe
/// at a time. It never types anything.
final class PracticeKeyboardView: UIView {
    enum Mode { case swipe, tap }

    let grid = KeyGridView()
    var mode = Mode.swipe { didSet { updateAccessibility() } }
    /// The page the grid shows, for tap practice.
    var page = KeyboardPage.letters
    /// Count a tap where the finger landed instead of where it lifted, as with Type when I touch a key.
    var tapsOnTouchDown = false
    var onTap: (TapCapture) -> Void = { _ in }
    var onSwipe: (PracticeCapture) -> Void = { _ in }
    var onProblem: (PracticeProblem) -> Void = { _ in }
    /// Room above the keys that the real keyboard gives to its preview strip.
    var stripHeight: CGFloat = 0 { didSet { if oldValue != stripHeight { setNeedsLayout() } } }
    var trailWidth: CGFloat = 8
    var trailColor = UIColor.label
    var trailEdge = UIColor.systemBackground

    private let edgeLayer = CAShapeLayer()
    private let trailLayer = CAShapeLayer()
    private var tracked: UITouch?
    private var points: [CGPoint] = []
    private var times: [Double] = []
    private var began: TimeInterval = 0
    private var spoiled = false
    private var lifted = false
    /// The swipe-back gestures switched off while the keyboard is showing.
    private var pausedGestures: [UIGestureRecognizer] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(grid)
        isMultipleTouchEnabled = true
        addGestureRecognizer(TouchClaimer())
        for layer in [edgeLayer, trailLayer] {
            layer.fillColor = nil
            layer.lineCap = .round
            layer.lineJoin = .round
            self.layer.addSublayer(layer)
        }
        // One element that passes touches straight through, so VoiceOver users can swipe on it.
        isAccessibilityElement = true
        accessibilityTraits = .allowsDirectInteraction
        accessibilityDirectTouchOptions = .silentOnTouch
        updateAccessibility()
    }

    private func updateAccessibility() {
        switch mode {
        case .swipe:
            accessibilityLabel = "Swipe area. Slide through the letters of the word shown."
            accessibilityHint = "Touch and slide with one finger, then lift."
        case .tap:
            accessibilityLabel = "Tap area. Tap the key shown, as you would to type."
            accessibilityHint = "Touch with one finger, then lift. Nothing is typed."
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grid.frame = CGRect(x: 0, y: stripHeight, width: bounds.width, height: max(bounds.height - stripHeight, 0))
        grid.layoutIfNeeded()
        edgeLayer.frame = bounds
        trailLayer.frame = bounds
    }

    // MARK: Swiping back

    /// A swipe to the right looks like going back, which since iOS 26 can start anywhere on the screen.
    /// The Back button and VoiceOver's scrub still leave the screen.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        pausedGestures.forEach { $0.isEnabled = true }
        pausedGestures = []
        guard window != nil else { return }
        var responder: UIResponder? = self
        while let current = responder, !(current is UINavigationController) { responder = current.next }
        guard let navigation = responder as? UINavigationController else { return }
        var gestures = [navigation.interactivePopGestureRecognizer]
        if #available(iOS 26.0, *) { gestures.append(navigation.interactiveContentPopGestureRecognizer) }
        pausedGestures = gestures.compactMap { $0 }.filter(\.isEnabled)
        pausedGestures.forEach { $0.isEnabled = false }
    }

    // MARK: Touches

    private func reset() {
        tracked = nil
        points = []
        times = []
        spoiled = false
        lifted = false
        hideTrail()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let down = event?.allTouches?.filter { $0.phase != .ended && $0.phase != .cancelled }.count ?? touches.count
        if tracked == nil, !spoiled, down == 1, let touch = touches.first {
            tracked = touch
            began = touch.timestamp
            points = [touch.location(in: grid)]
            times = [0]
        } else {
            // A second finger, as when zooming: this swipe doesn't count.
            spoiled = true
            hideTrail()
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let tracked, touches.contains(tracked), !spoiled else { return }
        for sample in event?.coalescedTouches(for: tracked) ?? [tracked] {
            points.append(sample.location(in: grid))
            times.append(max(sample.timestamp - began, 0))
        }
        showTrail()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let tracked, touches.contains(tracked) {
            lifted = true
            let point = tracked.location(in: grid)
            if points.last != point { points.append(point); times.append(max(tracked.timestamp - began, 0)) }
        }
        finishIfAllUp(event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        // The system took the touches, as with a Zoom gesture. Nothing is counted.
        reset()
    }

    private func finishIfAllUp(_ event: UIEvent?) {
        let stillDown = event?.allTouches?.contains { $0.phase != .ended && $0.phase != .cancelled } ?? false
        guard !stillDown else { return }
        defer { reset() }
        if spoiled { onProblem(.severalFingers); return }
        guard lifted, grid.geometry.keys.isEmpty == false else { return }
        if mode == .tap { finishTap(); return }
        let pitch = Double(grid.geometry.letterKeyWidth) + grid.spacing
        var length = 0.0
        for (a, b) in zip(points, points.dropFirst()) { length += hypot(b.x - a.x, b.y - a.y) }
        guard points.count >= 2, length >= pitch * 0.6 else { onProblem(.tooShort); return }
        onSwipe(PracticeCapture(points: points, times: times, letterCenters: grid.geometry.letterCenters, keyPitch: pitch))
    }

    /// A tap is where the finger lifts (where the keyboard would type), or where it landed when keys type on touch.
    private func finishTap() {
        guard let landing = tapsOnTouchDown ? points.first : points.last else { return }
        var length = 0.0
        for (a, b) in zip(points, points.dropFirst()) { length += hypot(b.x - a.x, b.y - a.y) }
        let pitch = Double(grid.geometry.letterKeyWidth) + grid.spacing
        guard length <= pitch * 0.6 else { onProblem(.slid); return }
        guard grid.bounds.contains(landing) else { onProblem(.offTheKeys); return }
        onTap(TapCapture(point: landing, grid: TapGrid(page: page, geometry: grid.geometry)))
    }

    // MARK: Trail

    private func showTrail() {
        guard trailWidth > 0, points.count > 1 else { return hideTrail() }
        let path = UIBezierPath()
        path.move(to: convert(points[0], from: grid))
        for point in points.dropFirst() { path.addLine(to: convert(point, from: grid)) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeLayer.path = path.cgPath
        edgeLayer.lineWidth = trailWidth + 6
        edgeLayer.strokeColor = trailEdge.cgColor
        trailLayer.path = path.cgPath
        trailLayer.lineWidth = trailWidth
        trailLayer.strokeColor = trailColor.cgColor
        CATransaction.commit()
    }

    private func hideTrail() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeLayer.path = nil
        trailLayer.path = nil
        CATransaction.commit()
    }
}

struct PracticeKeyboard: UIViewRepresentable {
    var theme: Theme
    var lettersLayout: KeyboardLayout
    var showsNumberRow: Bool
    var labelCase: TypingSettings.LabelCase
    var hiddenKeyIDs: Set<String>
    var stripHeight: CGFloat
    var trailWidth: Double
    var onSwipe: (PracticeCapture) -> Void = { _ in }
    var onProblem: (PracticeProblem) -> Void
    /// For tap practice: the page to draw and what to do with each tap.
    var mode = PracticeKeyboardView.Mode.swipe
    var page = KeyboardPage.letters
    var pageLayout: KeyboardLayout?
    var tapsOnTouchDown = false
    var onTap: (TapCapture) -> Void = { _ in }

    func makeUIView(context: Context) -> PracticeKeyboardView {
        let view = PracticeKeyboardView()
        configure(view)
        return view
    }

    func updateUIView(_ view: PracticeKeyboardView, context: Context) {
        configure(view)
    }

    private func configure(_ view: PracticeKeyboardView) {
        view.onSwipe = onSwipe
        view.onProblem = onProblem
        view.onTap = onTap
        view.mode = mode
        view.page = page
        view.tapsOnTouchDown = tapsOnTouchDown
        view.stripHeight = stripHeight
        view.trailWidth = CGFloat(trailWidth)
        view.trailColor = UIColor(theme.base.text)
        view.trailEdge = UIColor(theme.base.text.bestTextColor)
        view.backgroundColor = UIColor(theme.keyboardBackground)
        // The same settings the keyboard gives its own grid.
        view.grid.theme = theme
        view.grid.spacing = theme.effectiveKeySpacing
        view.grid.lettersLayout = lettersLayout
        view.grid.layout = pageLayout ?? lettersLayout
        view.grid.showsNumberRow = showsNumberRow
        view.grid.labelCase = labelCase
        view.grid.hiddenKeyIDs = hiddenKeyIDs
        view.setNeedsLayout()
    }
}

/// What the keyboard knows about the screen it sits on.
@MainActor
enum PracticeScreen {
    private static var scene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    /// The keyboard sizes itself from the screen, not from its own window.
    static func size(fallback: CGSize) -> CGSize {
        scene?.screen.bounds.size ?? fallback
    }

    static var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Phones with a home indicator get their globe from iOS, so the keyboard hides its own.
    static var hasHomeIndicator: Bool {
        (scene?.windows.first?.safeAreaInsets.bottom ?? 0) > 0
    }
}
