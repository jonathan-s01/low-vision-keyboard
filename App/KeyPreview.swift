import KeyboardCore
import KeyboardUI
import SwiftUI
import UIKit

/// One key, as VoiceOver and Voice Control see it.
final class KeyElement: UIAccessibilityElement {
    var onActivate: () -> Void = {}

    override func accessibilityActivate() -> Bool {
        onActivate()
        return true
    }
}

/// The keyboard drawn by the shared grid, with taps and accessibility on top.
final class KeyPreviewView: UIView {
    let grid = KeyGridView()
    var interactive = true
    var theme = Theme.starters[0]
    var layoutPage = KeyboardLayout.letters
    var selectedIDs: Set<String> = []
    var onToggle: (String) -> Void = { _ in }
    private var elements: [String: KeyElement] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(grid)
        layer.cornerRadius = 8
        layer.borderWidth = 2
        layer.masksToBounds = true
        isAccessibilityElement = false
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        updateBorder()
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self]) {
            (view: KeyPreviewView, _) in view.updateBorder()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func updateBorder() {
        layer.borderColor = UIColor.label.withAlphaComponent(0.6).cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        grid.frame = bounds
        grid.layoutIfNeeded()
        rebuildElements()
    }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        guard interactive, let placed = grid.geometry.key(at: gesture.location(in: grid)) else { return }
        onToggle(placed.key.id)
    }

    private func rebuildElements() {
        guard interactive else {
            accessibilityElements = []
            return
        }
        var live: [String: KeyElement] = [:]
        var ordered: [KeyElement] = []
        for placed in grid.geometry.keys {
            let id = placed.key.id
            let element = elements[id] ?? KeyElement(accessibilityContainer: self)
            let style = theme.style(for: placed.key, at: placed.position)
            let ratio = StyleEditing.textContrast(style, in: theme)
            element.accessibilityLabel = placed.key.spokenName
            let state = selectedIDs.contains(id) ? "Selected" : "Not selected"
            element.accessibilityValue = "\(state). \(ContrastWords.describe(ratio))"
            element.accessibilityHint = "Double tap to choose or unchoose this key."
            element.accessibilityTraits = .button
            element.accessibilityFrameInContainerSpace = placed.frame
            element.onActivate = { [weak self] in self?.onToggle(id) }
            live[id] = element
            ordered.append(element)
        }
        elements = live
        accessibilityElements = ordered
    }
}

struct KeyPreview: UIViewRepresentable {
    var theme: Theme
    var layout: KeyboardLayout
    var lettersLayout = KeyboardLayout.letters
    var spacing: Double
    var showsNumberRow: Bool
    var labelCase: TypingSettings.LabelCase
    var selectedIDs: Set<String> = []
    var interactive = true
    var onToggle: (String) -> Void = { _ in }

    func makeUIView(context: Context) -> KeyPreviewView {
        let view = KeyPreviewView()
        configure(view)
        return view
    }

    func updateUIView(_ view: KeyPreviewView, context: Context) {
        configure(view)
    }

    private func configure(_ view: KeyPreviewView) {
        view.interactive = interactive
        view.theme = theme
        view.selectedIDs = selectedIDs
        view.onToggle = onToggle
        view.backgroundColor = UIColor(theme.keyboardBackground)
        view.grid.theme = theme
        view.grid.lettersLayout = lettersLayout
        view.grid.layout = layout
        view.grid.spacing = spacing
        view.grid.showsNumberRow = showsNumberRow
        view.grid.labelCase = labelCase
        view.grid.selectedKeyIDs = selectedIDs
        view.setNeedsLayout()
        view.layoutIfNeeded()
    }
}

/// A small, still picture of a theme for lists.
struct ThemeThumbnail: View {
    let theme: Theme
    var arrangement = LetterArrangement.qwerty
    var customLayouts = CustomLayouts()

    var body: some View {
        KeyPreview(theme: theme, layout: KeyboardLayout.layout(for: .letters, arrangement: arrangement, custom: customLayouts) ?? .letters, spacing: theme.effectiveKeySpacing, showsNumberRow: false,
                   labelCase: .alwaysCapitals, interactive: false)
            .frame(height: 96)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
