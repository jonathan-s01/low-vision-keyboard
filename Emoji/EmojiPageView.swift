import KeyboardCore
import KeyboardUI
import UIKit

/// The emoji keyboard's page: favourites then categories in a scrolling grid, recent emoji in the column
/// above delete, and a bottom row with the globe, the category bar, return and search. Delete, the globe
/// and return keep the places they have on the letters page (`EmojiPageLayout`). The search button opens
/// `EmojiSearchView` over everything.
@MainActor
final class EmojiPageView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    var onEmoji: ((EmojiItem, _ fromRecents: Bool) -> Void)?
    /// Spoken while searching.
    var onSpeak: ((String) -> Void)?
    var onDelete: (() -> Void)?
    var onRepeatDelete: ((RepeatTick) -> Void)?
    var onReturn: (() -> Void)?
    /// Search opened or closed. The keyboard grows taller while it is open.
    var onSearchChanged: ((Bool) -> Void)?

    let globeButton = KeyButton(title: "🌐", spoken: "next keyboard")
    private let deleteButton = KeyButton(title: "⌫", spoken: "delete")
    private let returnButton = KeyButton(title: "⏎", spoken: "return")
    private let searchButton = KeyButton(title: "🔍", spoken: "search emoji")
    private lazy var deleteRepeat = RepeatAction(usesWords: true, onTap: { [weak self] in self?.onDelete?() },
                                                 onRepeat: { [weak self] in self?.onRepeatDelete?($0) })
    private let categoryBar = CategoryBarView()
    private let recentsColumn = UIScrollView()
    private var recentButtons: [KeyButton] = []
    private let flow = UICollectionViewFlowLayout()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let overlay = ChoiceOverlayView()
    private let search = EmojiSearchView()

    var keyFrames: PageKeyFrames? {
        didSet {
            guard oldValue != keyFrames else { return }
            search.keyFrames = keyFrames
            setNeedsLayout()
        }
    }
    var showsGlobe = true {
        didSet {
            globeButton.isHidden = !showsGlobe
            setNeedsLayout()
        }
    }
    var returnLabel = "⏎" { didSet { returnButton.title = returnLabel } }
    var returnSpokenName = "return" { didSet { returnButton.accessibilityLabel = returnSpokenName } }
    var policy = TouchPolicy(TypingSettings()) { didSet { deleteRepeat.policy = policy } }
    var isSearching: Bool { !search.isHidden }

    private var sections: [EmojiSection] = []
    private var recents: [EmojiItem] = []
    private var theme = Theme.starters[0]
    private var emojiSize: CGFloat = 44
    private var overlayItem: EmojiItem?

    override init(frame: CGRect) {
        super.init(frame: frame)
        collection.dataSource = self
        collection.delegate = self
        collection.backgroundColor = .clear
        collection.contentInsetAdjustmentBehavior = .never
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.identifier)
        collection.register(EmojiHeader.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                            withReuseIdentifier: EmojiHeader.identifier)
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        flow.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 8, right: 6)
        collection.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:))))
        recentsColumn.contentInsetAdjustmentBehavior = .never
        recentsColumn.showsVerticalScrollIndicator = false
        recentsColumn.alwaysBounceHorizontal = false
        recentsColumn.isDirectionalLockEnabled = true
        [collection, recentsColumn, categoryBar, globeButton, returnButton, searchButton, deleteButton, overlay, search]
            .forEach(addSubview)
        search.isHidden = true
        deleteRepeat.attach(to: deleteButton)
        returnButton.addAction(UIAction { [weak self] _ in self?.onReturn?() }, for: .touchUpInside)
        searchButton.accessibilityHint = "Opens search with letter keys"
        searchButton.addAction(UIAction { [weak self] _ in self?.openSearch() }, for: .touchUpInside)
        overlay.onSelect = { [weak self] index in self?.choseVariant(index) }
        overlay.onDismiss = { [weak self] in self?.overlay.hide() }
        search.onEmoji = { [weak self] item in self?.onEmoji?(item, false) }
        search.onDone = { [weak self] in self?.onReturn?(); self?.closeSearch() }
        search.onCancel = { [weak self] in self?.closeSearch() }
        search.onSpeak = { [weak self] text in self?.onSpeak?(text) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(sections: [EmojiSection], theme: Theme, emojiSize: Double, searchSize: Double, typing: TypingSettings) {
        self.sections = sections
        self.theme = theme
        self.emojiSize = max(CGFloat(emojiSize), 20)
        policy = TouchPolicy(typing)
        let style = theme.style(forKeyID: "backspace")
        deleteButton.apply(style, over: theme.keyboardBackground)
        globeButton.apply(theme.style(forKeyID: "nextKeyboard"), over: theme.keyboardBackground)
        returnButton.apply(theme.style(forKeyID: "return"), over: theme.keyboardBackground)
        searchButton.apply(style, over: theme.keyboardBackground)
        overlay.hide()
        search.configure(sections: sections, theme: theme, emojiSize: searchSize, typing: typing)
        rebuildCategoryBar()
        rebuildRecents()
        collection.reloadData()
        setNeedsLayout()
    }

    /// Recent emoji, newest first. The column keeps its order while the person taps in it.
    func setRecents(_ items: [EmojiItem]) {
        recents = items
        rebuildRecents()
        setNeedsLayout()
    }

    func cancelTimers() {
        deleteRepeat.cancel()
        overlay.hide()
        search.cancelTimers()
    }

    func stopRepeating() { deleteRepeat.stopRepeating() }

    // MARK: Category bar and recents

    private func rebuildCategoryBar() {
        let style = theme.style(forKeyID: "backspace")
        var buttons: [KeyButton] = []
        for (index, section) in sections.enumerated() {
            let button = KeyButton(title: section.icon, spoken: section.title)
            button.accessibilityHint = "Jumps to this category"
            button.apply(style, over: theme.keyboardBackground)
            button.addAction(UIAction { [weak self] _ in self?.jump(to: index) }, for: .touchUpInside)
            buttons.append(button)
        }
        categoryBar.setButtons(buttons)
    }

    private func rebuildRecents() {
        recentButtons.forEach { $0.removeFromSuperview() }
        let style = theme.base
        recentButtons = recents.map { item in
            let button = KeyButton(title: item.text, spoken: item.name)
            button.apply(style, over: theme.keyboardBackground)
            button.accessibilityHint = "Recent emoji"
            button.addAction(UIAction { [weak self] _ in self?.onEmoji?(item, true) }, for: .touchUpInside)
            recentsColumn.addSubview(button)
            return button
        }
    }

    private func jump(to section: Int) {
        guard sections.indices.contains(section) else { return }
        collection.layoutIfNeeded()
        let path = IndexPath(item: 0, section: section)
        let top = collection.layoutAttributesForSupplementaryElement(
            ofKind: UICollectionView.elementKindSectionHeader, at: path)?.frame.minY ?? 0
        let maxOffset = max(collection.contentSize.height - collection.bounds.height, 0)
        collection.setContentOffset(CGPoint(x: 0, y: min(top, maxOffset)), animated: false)
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    // MARK: Search

    private func openSearch() {
        search.reset()
        search.isHidden = false
        onSearchChanged?(true)
        setNeedsLayout()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func closeSearch() {
        search.cancelTimers()
        search.isHidden = true
        onSearchChanged?(false)
        setNeedsLayout()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    // MARK: Layout

    private var cellSide: CGFloat { max(emojiSize * 1.3, 44) }

    override func layoutSubviews() {
        super.layoutSubviews()
        overlay.frame = bounds
        search.frame = bounds
        let layout = EmojiPageLayout.make(page: bounds.size, frames: keyFrames, showsGlobe: showsGlobe)
        collection.frame = layout.grid
        deleteButton.frame = layout.delete
        deleteButton.fontSize = max(min(layout.delete.height * 0.62, layout.delete.width * 0.85), 18)
        globeButton.frame = layout.globe
        globeButton.fontSize = max(min(layout.globe.height * 0.45, 28), 18)
        returnButton.frame = layout.returnKey
        returnButton.fontSize = max(min(layout.returnKey.height * 0.5, 28), 18)
        searchButton.frame = layout.search
        searchButton.fontSize = max(min(layout.search.height * 0.5, 30), 18)
        categoryBar.frame = layout.categories

        recentsColumn.frame = layout.recents
        let cell = EmojiPageLayout.recentsCellHeight(in: layout.recents)
        var y: CGFloat = 0
        for button in recentButtons {
            button.frame = CGRect(x: 0, y: y, width: layout.recents.width, height: cell)
            button.fontSize = min(emojiSize, cell * 0.7)
            y += cell + EmojiPageLayout.gap
        }
        recentsColumn.contentSize = CGSize(width: layout.recents.width, height: max(y - EmojiPageLayout.gap, 0))
        flow.invalidateLayout()
    }

    // MARK: Data

    func numberOfSections(in collectionView: UICollectionView) -> Int { sections.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        sections[section].items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.identifier, for: indexPath)
        if let cell = cell as? EmojiCell {
            cell.configure(sections[indexPath.section].items[indexPath.item], size: emojiSize,
                           style: theme.base, background: theme.keyboardBackground)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        let view = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind, withReuseIdentifier: EmojiHeader.identifier, for: indexPath)
        if let header = view as? EmojiHeader {
            header.label.text = sections[indexPath.section].title
            header.label.textColor = UIColor(theme.base.text)
            header.label.font = .systemFont(ofSize: 22, weight: .bold)
            header.accessibilityLabel = sections[indexPath.section].title
        }
        return view
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        referenceSizeForHeaderInSection section: Int) -> CGSize {
        CGSize(width: collectionView.bounds.width, height: 36)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: EmojiPageLayout.gridColumns(width: collectionView.bounds.width, emojiSize: emojiSize).side,
               height: cellSide)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onEmoji?(sections[indexPath.section].items[indexPath.item], false)
    }

    // MARK: Skin tones

    @objc private func longPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began,
              let path = collection.indexPathForItem(at: gesture.location(in: collection)) else { return }
        let item = sections[path.section].items[path.item]
        guard item.takesSkinTone else { return }
        overlayItem = item
        let names = EmojiRules.skinToneNames.map { "\(item.name), \($0)" }
        overlay.show(choices: item.variants, names: names, theme: theme, fontSize: max(emojiSize, 36))
    }

    private func choseVariant(_ index: Int) {
        guard let item = overlayItem, item.variants.indices.contains(index) else { return }
        overlay.hide()
        let tone = EmojiRules.skinToneNames[min(index, EmojiRules.skinToneNames.count - 1)]
        let name = index == 0 ? item.name : "\(item.name), \(tone)"
        onEmoji?(EmojiItem(text: item.variants[index], name: name), false)
    }
}
