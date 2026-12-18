#if canImport(UIKit)
import KeyboardCore
import UIKit

extension UIColor {
    public convenience init(_ color: RGBAColor) {
        self.init(red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }
}

extension KeyFontWeight {
    public var uiWeight: UIFont.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        }
    }
}

extension KeyFontWeight {
    var symbolWeight: UIImage.SymbolWeight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        }
    }
}

/// Draws one page of keys. It handles no touches, so the keyboard and the app's preview
/// can each add their own behaviour on top.
public final class KeyGridView: UIView {
    public enum ShiftState: Sendable { case off, on, locked }

    public var layout = KeyboardLayout.letters { didSet { refresh(oldValue != layout) } }
    /// The letters page this grid belongs to. Other pages line up with it, so the page switch and
    /// delete keys stay put.
    public var lettersLayout = KeyboardLayout.letters { didSet { refresh(oldValue != lettersLayout) } }
    public var theme = Theme.starters[0] { didSet { refresh(oldValue != theme) } }
    public var spacing = 4.0 { didSet { refresh(oldValue != spacing) } }
    public var showsNumberRow = false { didSet { refresh(oldValue != showsNumberRow) } }
    public var labelCase = TypingSettings.LabelCase.alwaysCapitals { didSet { refresh(oldValue != labelCase) } }
    public var shiftState = ShiftState.off { didSet { refresh(oldValue != shiftState) } }
    public var hiddenKeyIDs: Set<String> = [] { didSet { refresh(oldValue != hiddenKeyIDs) } }
    /// Drawn with swapped colours: the key under a finger.
    public var pressedKeyIDs: Set<String> = [] { didSet { refresh(oldValue != pressedKeyIDs) } }
    /// Drawn with a thick two-tone outline: keys chosen in the theme editor.
    public var selectedKeyIDs: Set<String> = [] { didSet { refresh(oldValue != selectedKeyIDs) } }
    /// What VoiceOver calls the return key, such as "Send". The key itself always draws ⏎.
    public var returnLabel: String? { didSet { refresh(oldValue != returnLabel) } }
    /// The short word the return key shows, such as "Done" or "Go", when the field wants an action.
    /// Nil keeps the plain return symbol and the ordinary return style.
    public var returnTitle: String? { didSet { refresh(oldValue != returnTitle) } }

    /// Replaces the layout-based geometry, for grids whose frames come from somewhere else.
    public var geometryOverride: ((CGSize) -> KeyboardGeometry)? { didSet { refresh(true) } }

    public private(set) var geometry = KeyboardGeometry(layout: .letters, size: .zero, spacing: 4)

    public override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func refresh(_ changed: Bool) {
        guard changed else { return }
        updateGeometry()
        setNeedsDisplay()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        updateGeometry()
        setNeedsDisplay()
    }

    private func updateGeometry() {
        if let geometryOverride {
            geometry = geometryOverride(bounds.size)
            return
        }
        geometry = KeyboardGeometry(layout: layout, size: bounds.size, spacing: spacing,
                                    showsNumberRow: showsNumberRow, hidden: hiddenKeyIDs,
                                    numberRowGap: theme.numberRowGap, matching: lettersLayout)
    }

    /// What a key shows right now.
    public func label(for key: Key) -> String {
        switch key.action {
        case .character(let text) where text.count == 1 && text.first?.isLetter == true:
            return labelCase == .alwaysCapitals || shiftState != .off ? text.uppercased() : text
        case .shift: return shiftState == .locked ? "⇪" : "⇧"
        case .returnKey: return returnTitle ?? key.label
        default: return key.label
        }
    }

    public override func draw(_ rect: CGRect) {
        drawDivider()
        for placed in geometry.keys where placed.frame.width > 0 && placed.frame.height > 0 {
            drawKey(placed)
        }
    }

    /// The line between the number row and the letters.
    private func drawDivider() {
        let divider = theme.numberRowDivider
        guard divider.isOn, divider.thickness > 0, let y = geometry.dividerY else { return }
        let thickness = min(divider.thickness, max(theme.numberRowGap, 1))
        let path = UIBezierPath(rect: CGRect(x: 0, y: y - thickness / 2, width: bounds.width, height: thickness))
        UIColor(divider.color ?? theme.base.text).setFill()
        path.fill()
    }

    private func drawKey(_ placed: PlacedKey) {
        var placed = placed
        if placed.key.action == .returnKey, returnTitle != nil {
            var key = placed.key
            key.wantsAction = true
            placed = PlacedKey(key: key, position: placed.position, frame: placed.frame)
        }
        var style = theme.style(for: placed.key, at: placed.position)
        let shiftIsActive = placed.key.action == .shift && shiftState != .off
        if pressedKeyIDs.contains(placed.key.id) || shiftIsActive {
            let background = style.background.composited(over: theme.keyboardBackground)
            style.background = style.text.composited(over: background)
            style.text = background
        }
        let inset = style.borderWidth / 2
        let path = UIBezierPath(roundedRect: placed.frame.insetBy(dx: inset, dy: inset),
                                cornerRadius: style.cornerRadius)
        UIColor(style.background).setFill()
        path.fill()
        if style.borderWidth > 0 {
            UIColor(style.border).setStroke()
            path.lineWidth = style.borderWidth
            path.stroke()
        }
        if selectedKeyIDs.contains(placed.key.id) {
            // Black and white together stay visible on any colour.
            for (color, width) in [(UIColor.black, 7.0), (UIColor.white, 3.0)] {
                let outline = UIBezierPath(roundedRect: placed.frame.insetBy(dx: 3.5, dy: 3.5),
                                           cornerRadius: style.cornerRadius)
                color.setStroke()
                outline.lineWidth = width
                outline.stroke()
            }
        }
        if placed.key.action == .page(.tools), drawSymbol(KeyboardLayout.moreSymbolName, in: placed.frame, style: style) {
            return
        }
        drawLabel(label(for: placed.key), in: placed.frame, style: style)
    }

    /// An SF Symbol in the key's text colour, sized like a single character label.
    /// Returns false when the symbol is missing, so the text label is drawn instead.
    private func drawSymbol(_ name: String, in frame: CGRect, style: ResolvedKeyStyle) -> Bool {
        let space = frame.insetBy(dx: style.borderWidth + 2, dy: style.borderWidth + 1)
        let wanted = min(frame.height * 0.62, frame.width * 0.85) * style.fontScale
        let configuration = UIImage.SymbolConfiguration(pointSize: max(wanted, 1), weight: style.fontWeight.symbolWeight)
        guard space.width > 0, space.height > 0,
              let symbol = UIImage(systemName: name, withConfiguration: configuration)?
                .withTintColor(UIColor(style.text), renderingMode: .alwaysOriginal) else { return false }
        let fit = min(space.width / max(symbol.size.width, 1), space.height / max(symbol.size.height, 1), 1)
        let size = CGSize(width: symbol.size.width * fit, height: symbol.size.height * fit)
        symbol.draw(in: CGRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                               width: size.width, height: size.height))
        return true
    }

    /// Shrinks long labels to fit, and grows single characters to fill the key.
    private func drawLabel(_ text: String, in frame: CGRect, style: ResolvedKeyStyle) {
        let space = frame.insetBy(dx: style.borderWidth + 2, dy: style.borderWidth + 1)
        guard space.width > 0, space.height > 0 else { return }
        let share = text.count == 1 ? 0.62 : 0.4
        let wanted = min(frame.height * share, text.count == 1 ? frame.width * 0.85 : .infinity) * style.fontScale
        func measure(_ size: Double) -> (NSAttributedString, CGSize) {
            let string = NSAttributedString(string: text, attributes: [
                .font: UIFont.systemFont(ofSize: size, weight: style.fontWeight.uiWeight),
                .foregroundColor: UIColor(style.text),
            ])
            return (string, string.size())
        }
        var (string, size) = measure(wanted)
        let fit = min(space.width / max(size.width, 1), space.height / max(size.height, 1), 1)
        if fit < 1 { (string, size) = measure(wanted * fit) }
        string.draw(at: CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
    }
}
#endif
