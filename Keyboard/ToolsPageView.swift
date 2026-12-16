import KeyboardCore
import KeyboardUI
import UIKit

/// Cursor arrows, word and paragraph moves, reading, saved text and theme switching.
/// It scrolls when the screen is too short for every 48 point target.
@MainActor
final class ToolsPageView: UIView {
    var onMove: ((CursorMove, _ repeating: Bool) -> Void)?
    var onReadSentence: (() -> Void)?
    var onReadAll: (() -> Void)?
    var onTheme: ((UUID) -> Void)?
    var onSavedText: (() -> Void)?

    let bar = PageBarView()
    /// Where the letters page has delete, 123 and the globe. The page keeps clear of delete and the bar
    /// draws all three there.
    var keyFrames: PageKeyFrames? {
        didSet {
            guard oldValue != keyFrames else { return }
            bar.keyFrames = keyFrames
            setNeedsLayout()
        }
    }
    private var deleteFrame: CGRect? { keyFrames?.delete }
    private let scroll = UIScrollView()
    private var arrows: [KeyButton] = []
    private var moves: [KeyButton] = []
    private var actions: [KeyButton] = []
    private var themeButtons: [KeyButton] = []
    private var repeats: [RepeatAction] = []
    private var theme = Theme.starters[0]
    private var arrowStyle = Theme.starters[0].base

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(scroll)
        addSubview(bar)
        // Up and down work on paragraphs split by new lines, because iOS doesn't tell a keyboard
        // where a long line wraps on screen.
        arrows = [
            makeMove("◀", spoken: "move left", move: .characterBack, repeats: true),
            makeMove("▶", spoken: "move right", move: .characterForward, repeats: true),
            makeMove("▲", spoken: "move up a line", move: .lineUp, repeats: true,
                     hint: "Moves to the same place in the line above. Lines end at a new line, not where the text wraps."),
            makeMove("▼", spoken: "move down a line", move: .lineDown, repeats: true,
                     hint: "Moves to the same place in the line below. Lines end at a new line, not where the text wraps."),
        ]
        // Drawn as symbols, which scale to fit their key, so no arrow is ever clipped like a text glyph.
        for (button, name) in zip(arrows, ["arrowtriangle.left.fill", "arrowtriangle.right.fill",
                                           "arrowtriangle.up.fill", "arrowtriangle.down.fill"]) {
            button.symbolName = name
        }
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
        let saved = KeyButton(title: "Saved text")
        saved.accessibilityHint = "Opens your saved text"
        saved.addAction(UIAction { [weak self] _ in self?.onSavedText?() }, for: .touchUpInside)
        actions = [sentence, all, saved]
        (arrows + moves + actions).forEach(scroll.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func makeMove(_ title: String, spoken: String, move: CursorMove, repeats shouldRepeat: Bool,
                          hint: String? = nil) -> KeyButton {
        let button = KeyButton(title: title, spoken: spoken)
        button.accessibilityHint = hint
        if shouldRepeat {
            let action = RepeatAction(onTap: { [weak self] in self?.onMove?(move, false) },
                                      onRepeat: { [weak self] _ in self?.onMove?(move, true) })
            action.attach(to: button)
            repeats.append(action)
        } else {
            button.addAction(UIAction { [weak self] _ in self?.onMove?(move, false) }, for: .touchUpInside)
        }
        return button
    }

    func configure(themes: [Theme], currentID: UUID, theme: Theme, policy: TouchPolicy) {
        self.theme = theme
        bar.apply(theme: theme)
        bar.policy = policy
        repeats.forEach { $0.policy = policy }
        arrowStyle = theme.style(forKeyID: "backspace")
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

    func stopRepeating() {
        bar.stopRepeating()
        repeats.forEach { $0.stopRepeating() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let contentHeight = bar.contentHeight(pageHeight: bounds.height)
        let visible = contentHeight
        let width = PageDeleteKey.widthBesideDelete(deleteFrame, pageWidth: bounds.width)
        scroll.frame = CGRect(x: 0, y: 0, width: width, height: visible)
        bar.frame = bounds
        let gap: CGFloat = 8
        let rowHeight: CGFloat = 48
        var y = gap

        // Like a direction pad: left and right are tall, up and down are stacked between them.
        // The pad is sized to fit the visible room, so it is whole without scrolling.
        let pad = ArrowPadLayout.make(in: CGSize(width: width, height: visible), gap: gap)
        let padFrames = pad?.frames ?? [.zero, .zero, .zero, .zero]
        // arrows are left, right, up, down.
        for (button, frame) in zip(arrows, padFrames) {
            button.frame = frame
            button.fontSize = ArrowPadLayout.symbolSize(in: frame, labelScale: arrowStyle.fontScale)
        }
        y = (pad?.bounds.maxY ?? 0) + gap

        let moveColumns = width >= 340 ? 4 : 2
        y = place(moves, columns: moveColumns, y: y, height: rowHeight, gap: gap, width: width, fontSize: 18)
        y = place(actions, columns: width >= 340 ? 3 : 1, y: y, height: rowHeight, gap: gap, width: width, fontSize: 18)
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
