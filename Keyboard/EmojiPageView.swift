import KeyboardCore
import KeyboardUI
import UIKit

/// A jump bar, then favourites first and categories after, as system text in a reusing
/// collection view. The search button opens `EmojiSearchView`.
@MainActor
final class EmojiPageView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    var onEmoji: ((EmojiItem) -> Void)?
    /// Spoken while searching.
    var onSpeak: ((String) -> Void)?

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
    private let jumpBar = UIScrollView()
    private var jumpButtons: [KeyButton] = []
    private let flow = UICollectionViewFlowLayout()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let overlay = ChoiceOverlayView()
    private let search = EmojiSearchView()
    private var sections: [EmojiSection] = []
    private var theme = Theme.starters[0]
    private var emojiSize: CGFloat = 44
    private var overlayItem: EmojiItem?

    override init(frame: CGRect) {
        super.init(frame: frame)
        collection.dataSource = self
        collection.delegate = self
        collection.backgroundColor = .clear
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.identifier)
        collection.register(EmojiHeader.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                            withReuseIdentifier: EmojiHeader.identifier)
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        flow.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 8, right: 6)
        collection.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:))))
        jumpBar.showsHorizontalScrollIndicator = false
        [jumpBar, collection, bar, overlay, search].forEach(addSubview)
        search.isHidden = true
        overlay.onSelect = { [weak self] index in self?.choseVariant(index) }
        overlay.onDismiss = { [weak self] in self?.overlay.hide() }
        search.onEmoji = { [weak self] item in self?.onEmoji?(item) }
        search.onDone = { [weak self] in self?.closeSearch() }
        search.onSpeak = { [weak self] text in self?.onSpeak?(text) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(sections: [EmojiSection], theme: Theme, emojiSize: Double, typing: TypingSettings) {
        self.sections = sections
        self.theme = theme
        self.emojiSize = max(CGFloat(emojiSize), 20)
        bar.apply(theme: theme)
        overlay.hide()
        search.configure(sections: sections, theme: theme, emojiSize: emojiSize, typing: typing)
        rebuildJumpBar()
        collection.reloadData()
        setNeedsLayout()
    }

    func cancelTimers() {
        bar.cancelTimers()
        overlay.hide()
        search.cancelTimers()
    }

    // MARK: Jump bar

    private func rebuildJumpBar() {
        jumpButtons.forEach { $0.removeFromSuperview() }
        let style = theme.style(forKeyID: "backspace")
        var buttons: [KeyButton] = []
        let searchButton = KeyButton(title: "🔍", spoken: "search emoji")
        searchButton.addAction(UIAction { [weak self] _ in self?.openSearch() }, for: .touchUpInside)
        buttons.append(searchButton)
        for (index, section) in sections.enumerated() {
            let button = KeyButton(title: section.icon, spoken: section.title)
            button.accessibilityHint = "Jumps to this category"
            button.addAction(UIAction { [weak self] _ in self?.jump(to: index) }, for: .touchUpInside)
            buttons.append(button)
        }
        for button in buttons {
            button.apply(style, over: theme.keyboardBackground)
            jumpBar.addSubview(button)
        }
        jumpButtons = buttons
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

    private func openSearch() {
        search.reset()
        search.isHidden = false
    }

    private func closeSearch() {
        search.cancelTimers()
        search.isHidden = true
    }

    private var cellSide: CGFloat { max(emojiSize * 1.3, 44) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let contentHeight = bar.contentHeight(pageHeight: bounds.height)
        let jumpHeight: CGFloat = 52
        let width = PageDeleteKey.widthBesideDelete(deleteFrame, pageWidth: bounds.width)
        jumpBar.frame = CGRect(x: 0, y: 0, width: width, height: jumpHeight)
        var x: CGFloat = 6
        for button in jumpButtons {
            button.fontSize = 28
            button.frame = CGRect(x: x, y: 3, width: 52, height: jumpHeight - 6)
            x += 58
        }
        jumpBar.contentSize = CGSize(width: x, height: jumpHeight)
        collection.frame = CGRect(x: 0, y: jumpHeight, width: width,
                                  height: max(contentHeight - jumpHeight, 0))
        bar.frame = bounds
        overlay.frame = bounds
        search.frame = bounds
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
        let usable = collectionView.bounds.width - 12
        let columns = max(Int((usable + 4) / (cellSide + 4)), 1)
        let side = (usable - 4 * CGFloat(columns - 1)) / CGFloat(columns)
        return CGSize(width: max(side, 20), height: cellSide)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onEmoji?(sections[indexPath.section].items[indexPath.item])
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
        onEmoji?(EmojiItem(text: item.variants[index], name: name))
    }
}
