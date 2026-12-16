import KeyboardCore
import KeyboardUI
import UIKit

/// Emoji search: results above a small themed keyboard. Nothing typed here reaches the app.
@MainActor
final class EmojiSearchView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout,
                             TouchControllerDelegate {
    var onEmoji: ((EmojiItem) -> Void)?
    var onDone: (() -> Void)?
    /// Said when a key is typed or explored.
    var onSpeak: ((String) -> Void)?

    private let queryLabel = UILabel()
    private let doneButton = KeyButton(title: "Done", spoken: "done searching")
    private let flow = UICollectionViewFlowLayout()
    private lazy var results = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let hintLabel = UILabel()
    private let keys = KeyGridView()
    private let surface = TouchSurfaceView()
    private let touches = TouchController()

    private var query = SearchQuery()
    private var sections: [EmojiSection] = []
    private var found: [EmojiItem] = []
    private var theme = Theme.starters[0]
    private var emojiSize: CGFloat = 44

    override init(frame: CGRect) {
        super.init(frame: frame)
        queryLabel.adjustsFontSizeToFitWidth = true
        queryLabel.minimumScaleFactor = 0.5
        results.dataSource = self
        results.delegate = self
        results.backgroundColor = .clear
        results.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.identifier)
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        flow.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 0
        keys.layout = SearchLayout.layout
        surface.controller = touches
        touches.delegate = self
        touches.usesAccentsAndCursor = false
        touches.geometryProvider = { [weak keys] in
            keys?.geometry ?? KeyboardGeometry(layout: SearchLayout.layout, size: .zero, spacing: 0)
        }
        doneButton.addAction(UIAction { [weak self] _ in self?.onDone?() }, for: .touchUpInside)
        [queryLabel, doneButton, results, hintLabel, keys, surface].forEach(addSubview)
        surface.onLayout = { [weak self] in self?.syncAccessibility() }
        keys.isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(sections: [EmojiSection], theme: Theme, emojiSize: Double, typing: TypingSettings) {
        self.sections = sections
        self.theme = theme
        self.emojiSize = max(CGFloat(emojiSize), 20)
        keys.theme = theme
        keys.spacing = 3
        var policy = TouchPolicy(typing)
        policy.allowsSwipe = false
        touches.policy = policy
        doneButton.apply(theme.style(forKeyID: "backspace"), over: theme.keyboardBackground)
        queryLabel.textColor = UIColor(theme.base.text)
        queryLabel.font = .systemFont(ofSize: 24, weight: theme.base.fontWeight.uiWeight)
        hintLabel.textColor = UIColor(theme.base.text)
        hintLabel.font = .systemFont(ofSize: 20, weight: theme.base.fontWeight.uiWeight)
        refreshResults()
    }

    func reset() {
        query.clear()
        refreshResults()
        touches.cancelAll()
    }

    func cancelTimers() { touches.cancelAll() }

    private func refreshResults() {
        found = query.text.isEmpty ? [] : EmojiRules.results(query: query.text, in: sections)
        queryLabel.text = query.text.isEmpty ? "🔍 Type a name" : "🔍 " + query.text
        queryLabel.accessibilityLabel = query.text.isEmpty ? "Search. Empty." : "Search. \(query.text)"
        hintLabel.text = query.text.isEmpty ? "Type to find emoji by name" : (found.isEmpty ? "No emoji found" : nil)
        hintLabel.isHidden = !found.isEmpty
        results.reloadData()
        results.setContentOffset(.zero, animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 6
        let topHeight: CGFloat = 48
        let keysHeight = min(max(bounds.height * 0.5, 130), max(bounds.height - topHeight - 60, 100))
        doneButton.frame = CGRect(x: bounds.width - 96 - gap, y: gap / 2, width: 96, height: topHeight - gap)
        doneButton.fontSize = 20
        queryLabel.frame = CGRect(x: gap * 2, y: 0, width: doneButton.frame.minX - gap * 3, height: topHeight)
        let resultsHeight = bounds.height - topHeight - keysHeight
        results.frame = CGRect(x: 0, y: topHeight, width: bounds.width, height: max(resultsHeight, 0))
        hintLabel.frame = results.frame.insetBy(dx: 12, dy: 4)
        keys.frame = CGRect(x: 0, y: bounds.height - keysHeight, width: bounds.width, height: keysHeight)
        surface.frame = keys.frame
        flow.invalidateLayout()
    }

    private func syncAccessibility() {
        let infos = keys.geometry.keys.map {
            TouchSurfaceView.KeyInfo(placed: $0, label: $0.key.spokenName, value: nil,
                                     spellsOut: TouchRules.isLetter($0.key))
        }
        surface.setKeys(infos) { [weak self] placed in self?.touchCommit(placed) }
    }

    // MARK: Results

    func numberOfSections(in collectionView: UICollectionView) -> Int { 1 }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { found.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.identifier, for: indexPath)
        if let cell = cell as? EmojiCell {
            cell.configure(found[indexPath.item], size: emojiSize, style: theme.base,
                           background: theme.keyboardBackground)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let side = max(emojiSize * 1.3, 44)
        let usable = collectionView.bounds.width - 12
        let columns = max(Int((usable + 4) / (side + 4)), 1)
        return CGSize(width: max((usable - 4 * CGFloat(columns - 1)) / CGFloat(columns), 20), height: side)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onEmoji?(found[indexPath.item])
    }

    // MARK: TouchControllerDelegate

    func touchPressed(_ keyIDs: Set<String>, focus: PlacedKey?, popup: PlacedKey?) {
        keys.pressedKeyIDs = keyIDs
    }

    func touchAnnounce(_ key: PlacedKey) { onSpeak?(key.key.spokenName) }

    func touchCommit(_ key: PlacedKey) {
        switch key.key.action {
        case .character(let text):
            query.type(text)
            onSpeak?(text)
        case .space:
            query.space()
        case .backspace:
            query.deleteBackward()
        case .returnKey:
            onDone?()
            return
        default:
            return
        }
        refreshResults()
    }

    func touchRepeatDelete(_ tick: RepeatTick) {
        // Nothing is left to delete: stop repeating. There is no haptic here, it only concerns the text field.
        guard !query.text.isEmpty else {
            touches.stopRepeating()
            return
        }
        if tick.step == .word { query.deleteWord() } else { query.deleteBackward() }
        refreshResults()
    }

    func touchSwipe(_ points: [CGPoint], finished: Bool) {}
    func touchSwipeCancelled() {}
    func touchCursorBegan() {}
    func touchCursorMoved(by offset: Int) {}
    func touchChoices(for key: PlacedKey) {}
    func touchChoiceMoved(to point: CGPoint) {}
    func touchChoiceLifted(at point: CGPoint) {}
    func touchChoiceCancelled() {}
    func touchGlobe(from view: UIView, event: UIEvent) {}
    func touchSpeakLastWord() {}
    func touchOpenSavedText() {}
}
