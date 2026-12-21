import KeyboardCore
import KeyboardUI
import UIKit

/// The emoji keyboard's page: favourites, then recent emoji, then the categories, in one scrolling grid
/// across the whole width, and a bottom row with search, the globe, the category bar and delete
/// (`EmojiPageLayout`). There is no return key. The search button opens `EmojiSearchView` over everything.
@MainActor
final class EmojiPageView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    var onEmoji: ((EmojiItem, _ fromRecents: Bool) -> Void)?
    /// Spoken while searching.
    var onSpeak: ((String) -> Void)?
    var onDelete: (() -> Void)?
    var onRepeatDelete: ((RepeatTick) -> Void)?
    /// Search opened or closed. The keyboard grows taller while it is open.
    var onSearchChanged: ((Bool) -> Void)?

    let globeButton = KeyButton(title: "🌐", spoken: "next keyboard")
    private let deleteButton = KeyButton(title: "⌫", spoken: "delete")
    private let searchButton = KeyButton(title: "🔍", spoken: "search emoji")
    private lazy var deleteRepeat = RepeatAction(usesWords: true, onTap: { [weak self] in self?.onDelete?() },
                                                 onRepeat: { [weak self] in self?.onRepeatDelete?($0) })
    private let categoryBar = CategoryBarView()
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
    var policy = TouchPolicy(TypingSettings()) { didSet { deleteRepeat.policy = policy } }
    var isSearching: Bool { !search.isHidden }

    /// The favourites and categories. Search looks only in these, so recents never reorder its results.
    private var baseSections: [EmojiSection] = []
    /// What the grid shows: the favourites, then recents (when there are any), then the categories.
    private var sections: [EmojiSection] = []
    private var recents: [EmojiItem] = []
    private var theme = Theme.starters[0]
    private var emojiSize: CGFloat = 44
    private var overlayItem: EmojiItem?
    private var categoryButtons: [KeyButton] = []
    private var selectedSection = 0
    private var suppressSelectionTracking = false
    /// The bottom row's height in points. 0 follows the letters keyboard's bottom row.
    var barHeight: CGFloat = 0 {
        didSet { if oldValue != barHeight { setNeedsLayout() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        collection.dataSource = self
        collection.delegate = self
        collection.backgroundColor = .clear
        collection.removeSystemScrollChrome()
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.identifier)
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        flow.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 8, right: 6)
        collection.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:))))
        [collection, categoryBar, globeButton, searchButton, deleteButton, overlay, search]
            .forEach(addSubview)
        search.isHidden = true
        deleteRepeat.attach(to: deleteButton)
        searchButton.accessibilityHint = "Opens search with letter keys"
        searchButton.addAction(UIAction { [weak self] _ in self?.openSearch() }, for: .touchUpInside)
        overlay.onSelect = { [weak self] index in self?.choseVariant(index) }
        overlay.onDismiss = { [weak self] in self?.overlay.hide() }
        search.onEmoji = { [weak self] item in self?.onEmoji?(item, false) }
        search.onDone = { [weak self] in self?.closeSearch() }
        search.onCancel = { [weak self] in self?.closeSearch() }
        search.onSpeak = { [weak self] text in self?.onSpeak?(text) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(sections: [EmojiSection], theme: Theme, emojiSize: Double, searchSize: Double, typing: TypingSettings) {
        baseSections = sections
        self.theme = theme
        self.emojiSize = max(CGFloat(emojiSize), 20)
        policy = TouchPolicy(typing)
        deleteButton.apply(theme.style(forKeyID: "backspace"), over: theme.keyboardBackground)
        globeButton.apply(theme.style(forKeyID: "nextKeyboard"), over: theme.keyboardBackground)
        searchButton.apply(theme.style(forEmojiPart: .search), over: theme.keyboardBackground)
        overlay.hide()
        search.configure(sections: sections, theme: theme, emojiSize: searchSize, typing: typing)
        reloadSections()
    }

    /// Recent emoji, newest first. The keyboard only calls this when it appears, so the grid never
    /// rearranges under a finger that is tapping in it.
    func setRecents(_ items: [EmojiItem]) {
        guard items != recents else { return }
        recents = items
        reloadSections()
    }

    static let recentsTitle = "Recent"

    /// Which themable part a section's cells are.
    static func part(forSectionTitled title: String) -> EmojiPart {
        switch title {
        case EmojiRules.favouritesTitle: .favourite
        case recentsTitle: .recent
        default: .cell
        }
    }

    /// Builds the grid's sections and tells UIKit. Every section header is registered under its own
    /// reuse identifier, so a header view is never recycled for another section and can't show or
    /// speak a stale title.
    private func reloadSections() {
        var all = baseSections
        if !recents.isEmpty {
            let favourites = all.first?.title == EmojiRules.favouritesTitle ? 1 : 0
            all.insert(EmojiSection(title: Self.recentsTitle, icon: "🕘", items: recents), at: favourites)
        }
        let titlesChanged = all.map(\.title) != sections.map(\.title)
        sections = all
        for index in sections.indices {
            collection.register(EmojiHeader.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                                withReuseIdentifier: EmojiHeader.identifier(for: index))
        }
        rebuildCategoryBar()
        collection.reloadData()
        setNeedsLayout()
        // VoiceOver keeps what it read about the old headings until told the screen changed.
        if titlesChanged, !collection.isHidden { UIAccessibility.post(notification: .layoutChanged, argument: nil) }
    }

    func cancelTimers() {
        deleteRepeat.cancel()
        overlay.hide()
        search.cancelTimers()
    }

    func stopRepeating() { deleteRepeat.stopRepeating() }

    // MARK: Category bar and recents

    private func rebuildCategoryBar() {
        var buttons: [KeyButton] = []
        for (index, section) in sections.enumerated() {
            let button = KeyButton(title: section.icon, spoken: section.title)
            button.accessibilityHint = "Jumps to this category"
            button.addAction(UIAction { [weak self] _ in self?.jump(to: index) }, for: .touchUpInside)
            buttons.append(button)
        }
        categoryButtons = buttons
        selectedSection = min(selectedSection, max(sections.count - 1, 0))
        styleCategoryButtons()
        let bar = theme.style(forEmojiPart: .categoryBar)
        categoryBar.backgroundColor = UIColor(bar.background)
        categoryBar.layer.cornerRadius = bar.cornerRadius
        categoryBar.layer.borderWidth = bar.borderWidth
        categoryBar.layer.borderColor = UIColor(bar.border).cgColor
        categoryBar.setButtons(buttons)
    }

    /// The category on screen gets the selected style, which looks like the others until a theme sets it.
    private func styleCategoryButtons() {
        for (index, button) in categoryButtons.enumerated() {
            let selected = index == selectedSection
            button.apply(theme.style(forEmojiPart: selected ? .categorySelected : .category), over: theme.keyboardBackground)
            button.accessibilityTraits = selected ? [.keyboardKey, .selected] : .keyboardKey
        }
    }

    /// The last section whose heading has reached the top of the grid.
    private func updateSelectedSection() {
        guard !suppressSelectionTracking, !sections.isEmpty else { return }
        let top = collection.contentOffset.y + 1
        var current = 0
        for index in sections.indices {
            let frame = collection.layoutAttributesForSupplementaryElement(
                ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: index))?.frame
            if let frame, frame.minY <= top { current = index }
        }
        guard current != selectedSection else { return }
        selectedSection = current
        styleCategoryButtons()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === collection { updateSelectedSection() }
    }

    private func jump(to section: Int) {
        guard sections.indices.contains(section) else { return }
        collection.layoutIfNeeded()
        let path = IndexPath(item: 0, section: section)
        let top = collection.layoutAttributesForSupplementaryElement(
            ofKind: UICollectionView.elementKindSectionHeader, at: path)?.frame.minY ?? 0
        let maxOffset = max(collection.contentSize.height - collection.bounds.height, 0)
        suppressSelectionTracking = true
        collection.setContentOffset(CGPoint(x: 0, y: min(top, maxOffset)), animated: false)
        suppressSelectionTracking = false
        selectedSection = section
        styleCategoryButtons()
        // No accessibility notification: VoiceOver's focus is on the category button the person just
        // pressed, and that is where it should stay. A notification here moved it, and the headings
        // were then read from stale views.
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
        let layout = EmojiPageLayout.make(page: bounds.size, frames: keyFrames, showsGlobe: showsGlobe, barHeight: barHeight)
        collection.frame = layout.grid
        deleteButton.frame = layout.delete
        deleteButton.fontSize = max(min(layout.delete.height * 0.62, layout.delete.width * 0.85), 18)
        globeButton.frame = layout.globe
        globeButton.fontSize = max(min(layout.globe.height * 0.45, 28), 18)
        searchButton.frame = layout.search
        searchButton.fontSize = max(min(layout.search.height * 0.5, 30), 18)
        categoryBar.frame = layout.categories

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
                           style: theme.style(forEmojiPart: Self.part(forSectionTitled: sections[indexPath.section].title)),
                           background: theme.keyboardBackground)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        let view = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind, withReuseIdentifier: EmojiHeader.identifier(for: indexPath.section), for: indexPath)
        if let header = view as? EmojiHeader {
            header.configure(title: sections[indexPath.section].title, style: theme.style(forEmojiPart: .heading))
        }
        return view
    }

    func collectionView(_ collectionView: UICollectionView, willDisplaySupplementaryView view: UICollectionReusableView,
                        forElementKind elementKind: String, at indexPath: IndexPath) {
        // Set again as the view appears, so what VoiceOver reads is always this section's title.
        guard let header = view as? EmojiHeader, sections.indices.contains(indexPath.section) else { return }
        header.configure(title: sections[indexPath.section].title, style: theme.style(forEmojiPart: .heading))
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
        onEmoji?(sections[indexPath.section].items[indexPath.item], sections[indexPath.section].title == Self.recentsTitle)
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
