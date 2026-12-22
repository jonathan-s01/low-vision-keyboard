import KeyboardCore
import KeyboardUI
import UIKit

/// Emoji search. It covers the whole emoji keyboard, which grows taller while it is open, so nothing is
/// squashed:
///
/// - the matching emoji scroll on the left two thirds of the top area, and the query is on the right third;
/// - the letter keys take the letters page's own frames, so delete is where delete always is;
/// - Cancel sits where ABC is on the other pages (the bottom left) and Done where return is.
///
/// Nothing typed here reaches the app, until an emoji is tapped.
@MainActor
final class EmojiSearchView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout,
                             TouchControllerDelegate {
    var onEmoji: ((EmojiItem) -> Void)?
    var onDone: (() -> Void)?
    var onCancel: (() -> Void)?
    /// Said when a key is typed or explored.
    var onSpeak: ((String) -> Void)?

    var keyFrames: PageKeyFrames? {
        didSet {
            guard oldValue != keyFrames else { return }
            setNeedsLayout()
        }
    }

    private let queryLabel = UILabel()
    private let flow = UICollectionViewFlowLayout()
    private lazy var results = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let hintLabel = UILabel()
    private let keys = KeyGridView()
    private let surface = TouchSurfaceView()
    private let touches = TouchController()
    private var layout = EmojiSearchLayout()

    private var query = SearchQuery()
    private var sections: [EmojiSection] = []
    private var found: [EmojiItem] = []
    private var theme = Theme.starters[0]
    private var emojiSize: CGFloat = 32

    override init(frame: CGRect) {
        super.init(frame: frame)
        queryLabel.numberOfLines = 0
        queryLabel.adjustsFontSizeToFitWidth = true
        queryLabel.minimumScaleFactor = 0.4
        queryLabel.lineBreakMode = .byTruncatingHead
        queryLabel.isAccessibilityElement = true
        results.dataSource = self
        results.delegate = self
        results.backgroundColor = .clear
        results.removeSystemScrollChrome()
        results.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.identifier)
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        flow.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 0
        keys.geometryOverride = { [weak self] _ in
            guard let self else { return KeyboardGeometry(size: .zero, keys: []) }
            return layout.geometry(page: bounds.size)
        }
        surface.controller = touches
        touches.delegate = self
        touches.usesAccentsAndCursor = false
        touches.geometryProvider = { [weak keys] in keys?.geometry ?? KeyboardGeometry(size: .zero, keys: []) }
        [queryLabel, results, hintLabel, keys, surface].forEach(addSubview)
        surface.onLayout = { [weak self] in self?.syncAccessibility() }
        keys.isAccessibilityElement = false
        // Opaque, so the page underneath doesn't show through.
        isOpaque = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(sections: [EmojiSection], theme: Theme, emojiSize: Double, typing: TypingSettings) {
        self.sections = sections
        self.theme = theme
        self.emojiSize = max(CGFloat(emojiSize), 16)
        backgroundColor = UIColor(theme.keyboardBackground)
        keys.theme = theme
        keys.spacing = theme.effectiveKeySpacing
        var policy = TouchPolicy(typing)
        policy.allowsSwipe = false
        touches.policy = policy
        queryLabel.textColor = UIColor(theme.base.text)
        queryLabel.font = .systemFont(ofSize: 30, weight: theme.base.fontWeight.uiWeight)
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
        queryLabel.text = query.text.isEmpty ? "Type a name" : query.text
        queryLabel.accessibilityLabel = query.text.isEmpty ? "Search. Empty." : "Search. \(query.text)"
        hintLabel.text = query.text.isEmpty ? "Type to find emoji by name" : (found.isEmpty ? "No emoji found" : nil)
        hintLabel.isHidden = !found.isEmpty
        results.reloadData()
        results.setContentOffset(.zero, animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layout = EmojiSearchLayout.make(page: bounds.size, frames: keyFrames)
        results.frame = layout.results
        queryLabel.frame = layout.query
        hintLabel.frame = layout.results.insetBy(dx: 12, dy: 4)
        let area = layout.keyArea(page: bounds.size)
        keys.frame = area
        surface.frame = area
        keys.setNeedsLayout()
        flow.invalidateLayout()
    }

    private func syncAccessibility() {
        let infos = keys.geometry.keys.map {
            TouchSurfaceView.KeyInfo(placed: $0, label: $0.key.spokenName, value: nil,
                                     spellsOut: TouchRules.isLetter($0.key))
        }
        surface.setKeys(infos, spacing: CGFloat(theme.effectiveKeySpacing),
                        onActivate: { [weak self] placed in self?.touches.accessibilityActivated(placed) })
    }

    // MARK: Results

    func numberOfSections(in collectionView: UICollectionView) -> Int { 1 }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { found.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.identifier, for: indexPath)
        if let cell = cell as? EmojiCell {
            cell.configure(found[indexPath.item], size: emojiSize, style: theme.style(forEmojiPart: .cell),
                           background: theme.keyboardBackground)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: EmojiPageLayout.gridColumns(width: collectionView.bounds.width, emojiSize: emojiSize).side,
               height: max(emojiSize * 1.3, 44))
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
        case .page:
            onCancel?()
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

    func touchSwipe(_ points: [CGPoint], times: [TimeInterval], finished: Bool) {}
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
