import KeyboardCore
import KeyboardUI
import UIKit

/// The More page: a direction pad, paragraph moves, speaking the word and sentence at the cursor, saved
/// text, paste, reading all text, and a themes list that opens as a page of its own.
///
/// Frames come from `ToolsPageLayout`, which works from the letters page's key frames, so delete, ABC
/// and the globe never move. The page covers the whole keyboard, including the area of the preview strip,
/// so nothing sits behind a thick bar. The left part scrolls only when the room is too short.
@MainActor
final class ToolsPageView: UIView {
    var onMove: ((CursorMove, _ repeating: Bool) -> Void)?
    var onSpeakWord: (() -> Void)?
    var onSpeakSentence: (() -> Void)?
    var onReadAll: (() -> Void)?
    var onPaste: (() -> Void)?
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
    var showsNextKeyboard = true {
        didSet {
            guard oldValue != showsNextKeyboard else { return }
            setNeedsLayout()
        }
    }
    /// Paste needs Full Access to read the clipboard.
    var canPaste = false {
        didSet { updatePaste() }
    }

    private let scroll = UIScrollView()
    /// left, up, right, previous word, down, next word.
    private var pad: [KeyButton] = []
    /// start of paragraph, end of paragraph, themes.
    private var utility: [KeyButton] = []
    private var speak: [KeyButton] = []
    /// saved text, paste, read all.
    private var bottom: [KeyButton] = []
    private let backButton = KeyButton(title: "Back", spoken: "back to more")
    private var themeButtons: [KeyButton] = []
    private var repeats: [RepeatAction] = []
    private var theme = Theme.starters[0]
    private var arrowStyle = Theme.starters[0].base
    private var showsThemes = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.removeSystemScrollChrome()
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceHorizontal = false
        scroll.isDirectionalLockEnabled = true
        addSubview(scroll)
        // Up and down work on paragraphs split by new lines, because iOS doesn't tell a keyboard
        // where a long line wraps on screen.
        let lineHint = "Lines end at a new line, not where the text wraps."
        pad = [
            makeMove("◀", spoken: "move left", move: .characterBack),
            makeMove("▲", spoken: "move up a line", move: .lineUp,
                     hint: "Moves to the same place in the line above. \(lineHint)"),
            makeMove("▶", spoken: "move right", move: .characterForward),
            makeMove("◀ Word", spoken: "previous word", move: .wordBack),
            makeMove("▼", spoken: "move down a line", move: .lineDown,
                     hint: "Moves to the same place in the line below. \(lineHint)"),
            makeMove("Word ▶", spoken: "next word", move: .wordForward),
        ]
        // Arrows are symbols, which scale to fit their key, so none is ever clipped like a text glyph.
        for (index, name) in [(0, "arrowtriangle.left.fill"), (1, "arrowtriangle.up.fill"),
                              (2, "arrowtriangle.right.fill"), (4, "arrowtriangle.down.fill")] {
            pad[index].symbolName = name
        }
        utility = [
            makeMove("⇤ Start", spoken: "start of paragraph", move: .paragraphStart, repeats: false),
            makeMove("End ⇥", spoken: "end of paragraph", move: .paragraphEnd, repeats: false),
            makeButton("Themes", spoken: "themes", hint: "Opens the list of looks") { [weak self] in self?.setThemes(true) },
        ]
        let word = makeButton("Speak\nword", spoken: "speak word", hint: "Says the word at the cursor") { [weak self] in
            self?.onSpeakWord?()
        }
        let sentence = makeButton("Speak\nsentence", spoken: "speak sentence",
                                  hint: "Says the sentence at the cursor") { [weak self] in self?.onSpeakSentence?() }
        speak = [word, sentence]
        speak.forEach { $0.allowsTwoLines = true }
        let saved = makeButton("Saved text", hint: "Opens your saved text") { [weak self] in self?.onSavedText?() }
        let paste = makeButton("Paste", hint: "Types what you last copied") { [weak self] in self?.onPaste?() }
        let all = makeButton("Read all", hint: "Tap again to stop") { [weak self] in self?.onReadAll?() }
        bottom = [saved, paste, all]
        backButton.addAction(UIAction { [weak self] _ in self?.setThemes(false) }, for: .touchUpInside)
        backButton.isHidden = true
        (pad + utility).forEach(scroll.addSubview)
        (speak + bottom + [backButton]).forEach(addSubview)
        // The bar goes last so it is on top, but it only takes touches on its own buttons.
        addSubview(bar)
        updatePaste()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func makeButton(_ title: String, spoken: String? = nil, hint: String? = nil,
                            action: @escaping () -> Void) -> KeyButton {
        let button = KeyButton(title: title, spoken: spoken)
        button.accessibilityHint = hint
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func makeMove(_ title: String, spoken: String, move: CursorMove, repeats shouldRepeat: Bool = true,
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

    /// With VoiceOver direct touch, the buttons here take touches at once too, so arrows repeat when held.
    func setDirectTouch(_ on: Bool) {
        for button in pad + utility + speak + bottom + [backButton] {
            if on { button.accessibilityTraits.insert(.allowsDirectInteraction) }
            else { button.accessibilityTraits.remove(.allowsDirectInteraction) }
        }
    }

    func configure(themes: [Theme], currentID: UUID, theme: Theme, policy: TouchPolicy) {
        self.theme = theme
        bar.apply(theme: theme)
        bar.policy = policy
        repeats.forEach { $0.policy = policy }
        arrowStyle = theme.style(forKeyID: "backspace")
        for button in pad + utility + speak + bottom + [backButton] { button.apply(arrowStyle, over: theme.keyboardBackground) }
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
            button.isHidden = !showsThemes
            scroll.addSubview(button)
            return button
        }
        updatePaste()
        setNeedsLayout()
    }

    /// Opens or closes the themes list. The page starts on the tools every time it appears.
    func setThemes(_ on: Bool) {
        guard on != showsThemes else { return }
        showsThemes = on
        scroll.contentOffset = .zero
        for button in pad + utility { button.isHidden = on }
        themeButtons.forEach { $0.isHidden = !on }
        speak.forEach { $0.isHidden = on }
        bottom.forEach { $0.isHidden = on }
        backButton.isHidden = !on
        setNeedsLayout()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    func resetToTools() { setThemes(false) }

    private func updatePaste() {
        guard bottom.count == 3 else { return }
        let paste = bottom[1]
        paste.isEnabled = canPaste
        paste.alpha = canPaste ? 1 : 0.45
        paste.accessibilityTraits = canPaste ? .keyboardKey : [.keyboardKey, .notEnabled]
        paste.accessibilityHint = canPaste ? "Types what you last copied" : "Needs Full Access, which you can turn on in Settings"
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
        bar.frame = bounds
        let layout = ToolsPageLayout.make(page: bounds.size, frames: keyFrames, showsNextKeyboard: showsNextKeyboard)
        scroll.frame = layout.visible
        // Nothing may scroll the keys out of place while the page isn't meant to scroll.
        if !scroll.isScrollEnabled || scroll.contentOffset.y < 0 { scroll.contentOffset = .zero }
        let gap = ToolsPageLayout.gap

        if showsThemes {
            let columns = ToolsPageLayout.themeColumns(width: layout.visible.width)
            let cellWidth = (layout.visible.width - gap * CGFloat(columns + 1)) / CGFloat(columns)
            let height = max(min(layout.visible.height / 3, 56), 48)
            for (index, button) in themeButtons.enumerated() {
                let row = index / columns
                button.fontSize = 18
                button.frame = CGRect(x: gap + CGFloat(index % columns) * (cellWidth + gap),
                                      y: gap + CGFloat(row) * (height + gap), width: cellWidth, height: height)
            }
            let rows = (themeButtons.count + columns - 1) / columns
            scroll.contentSize = CGSize(width: layout.visible.width, height: gap + CGFloat(rows) * (height + gap))
            if layout.back != .zero { backButton.frame = layout.back; backButton.fontSize = 20 }
            return
        }

        for (button, frame) in zip(pad, layout.pad) {
            button.frame = frame
            button.fontSize = button.symbolName != nil
                ? ToolsPageLayout.symbolSize(in: frame, labelScale: arrowStyle.fontScale)
                : max(min(frame.height * 0.36, frame.width * 0.2), 14)
        }
        for (button, frame) in zip(utility, layout.utility) {
            button.frame = frame
            button.fontSize = max(min(frame.height * 0.4, 20), 14)
        }
        scroll.contentSize = CGSize(width: layout.visible.width, height: layout.contentHeight)
        scroll.isScrollEnabled = layout.contentHeight > layout.visible.height + 0.5
        for (button, frame) in zip(speak, layout.speak) {
            button.frame = frame
            button.fontSize = max(min(frame.width * 0.28, 17), 11)
        }
        for (button, frame) in zip(bottom, layout.bottom) {
            button.frame = frame
            button.fontSize = max(min(frame.height * 0.42, 20), 14)
        }
    }
}
