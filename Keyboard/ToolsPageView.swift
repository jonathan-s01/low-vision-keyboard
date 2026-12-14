import KeyboardCore
import KeyboardUI
import UIKit

/// Cursor arrows, word and paragraph moves, reading and theme switching.
/// It scrolls when the screen is too short for every 48 point target.
@MainActor
final class ToolsPageView: UIView {
    var onMove: ((CursorMove) -> Void)?
    var onReadSentence: (() -> Void)?
    var onReadAll: (() -> Void)?
    var onTheme: ((UUID) -> Void)?

    let bar = PageBarView()
    private let scroll = UIScrollView()
    private var arrows: [KeyButton] = []
    private var moves: [KeyButton] = []
    private var actions: [KeyButton] = []
    private var themeButtons: [KeyButton] = []
    private var repeats: [RepeatAction] = []
    private var theme = Theme.starters[0]

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(scroll)
        addSubview(bar)
        arrows = [
            makeMove("◀", spoken: "move left", move: .characterBack, repeats: true),
            makeMove("▶", spoken: "move right", move: .characterForward, repeats: true),
        ]
        moves = [
            makeMove("◀ Word", spoken: "word left", move: .wordBack, repeats: true),
            makeMove("Word ▶", spoken: "word right", move: .wordForward, repeats: true),
            makeMove("⇤ Start", spoken: "start of paragraph", move: .paragraphStart, repeats: false),
            makeMove("End ⇥", spoken: "end of paragraph", move: .paragraphEnd, repeats: false),
        ]
        let sentence = KeyButton(title: "Read sentence")
        sentence.addAction(UIAction { [weak self] _ in self?.onReadSentence?() }, for: .touchUpInside)
        let all = KeyButton(title: "Read all")
        all.accessibilityHint = "Tap again to stop"
        all.addAction(UIAction { [weak self] _ in self?.onReadAll?() }, for: .touchUpInside)
        actions = [sentence, all]
        (arrows + moves + actions).forEach(scroll.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func makeMove(_ title: String, spoken: String, move: CursorMove, repeats shouldRepeat: Bool) -> KeyButton {
        let button = KeyButton(title: title, spoken: spoken)
        if shouldRepeat {
            let action = RepeatAction { [weak self] in self?.onMove?(move) }
            action.attach(to: button)
            repeats.append(action)
        } else {
            button.addAction(UIAction { [weak self] _ in self?.onMove?(move) }, for: .touchUpInside)
        }
        return button
    }

    func configure(themes: [Theme], currentID: UUID, theme: Theme, policy: TouchPolicy) {
        self.theme = theme
        bar.apply(theme: theme)
        bar.policy = policy
        repeats.forEach { $0.policy = policy }
        let arrowStyle = theme.style(forKeyID: "backspace")
        for button in arrows + moves + actions { button.apply(arrowStyle, over: theme.keyboardBackground) }
        themeButtons.forEach { $0.removeFromSuperview() }
        themeButtons = themes.map { item in
            let isCurrent = item.id == currentID
            let button = KeyButton(title: isCurrent ? "✓ \(item.name)" : item.name, spoken: item.name)
            var style = item.base
            // The look of the theme it switches to, with a thick border and a tick for the current one.
            if isCurrent { style.borderWidth += 4 }
            button.apply(style, over: item.keyboardBackground)
            button.accessibilityValue = isCurrent ? "current" : nil
            button.accessibilityHint = "Switches the keyboard to this look"
            button.addAction(UIAction { [weak self] _ in self?.onTheme?(item.id) }, for: .touchUpInside)
            scroll.addSubview(button)
            return button
        }
        setNeedsLayout()
    }

    func cancelTimers() {
        bar.cancelTimers()
        repeats.forEach { $0.cancel() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let barHeight = KeyboardSizing.barHeight(content: bounds.height)
        let visible = bounds.height - barHeight
        scroll.frame = CGRect(x: 0, y: 0, width: bounds.width, height: visible)
        bar.frame = CGRect(x: 0, y: bounds.height - barHeight, width: bounds.width, height: barHeight)
        let gap: CGFloat = 8
        let width = bounds.width
        let rowHeight: CGFloat = 48
        var y = gap

        let arrowHeight = max(visible * 0.5 - gap, 72)
        place(arrows, columns: 2, y: y, height: arrowHeight, gap: gap, width: width, fontSize: arrowHeight * 0.5)
        y += arrowHeight + gap

        let moveColumns = width >= 340 ? 4 : 2
        y = place(moves, columns: moveColumns, y: y, height: rowHeight, gap: gap, width: width, fontSize: 18)
        y = place(actions, columns: 2, y: y, height: rowHeight, gap: gap, width: width, fontSize: 18)
        let themeColumns = max(Int((width - gap) / (150 + gap)), 1)
        y = place(themeButtons, columns: themeColumns, y: y, height: rowHeight, gap: gap, width: width, fontSize: 18)
        scroll.contentSize = CGSize(width: width, height: y)
    }

    /// Lays buttons out in rows and returns the y below the last row.
    @discardableResult
    private func place(_ buttons: [KeyButton], columns: Int, y: CGFloat, height: CGFloat, gap: CGFloat,
                       width: CGFloat, fontSize: CGFloat) -> CGFloat {
        guard !buttons.isEmpty else { return y }
        let cellWidth = (width - gap * CGFloat(columns + 1)) / CGFloat(columns)
        for (index, button) in buttons.enumerated() {
            let row = index / columns
            let column = index % columns
            button.fontSize = fontSize
            button.frame = CGRect(x: gap + CGFloat(column) * (cellWidth + gap),
                                  y: y + CGFloat(row) * (height + gap), width: cellWidth, height: height)
        }
        let rows = (buttons.count + columns - 1) / columns
        return y + CGFloat(rows) * (height + gap)
    }
}
