import KeyboardCore
import KeyboardUI
import UIKit

/// The second keyboard, for emoji only. It shares settings, themes and speech with the main keyboard
/// through the app group, and keeps delete, the globe and return where the letters page has them.
final class EmojiKeyboardViewController: UIInputViewController {
    private var settings = KeyboardSettings()
    private var theme = Theme.starters[0]
    private var sections: [EmojiSection] = []
    private var emojiLoaded = false
    private var emojiLoading = false

    private let page = EmojiPageView()
    private let speech = SpeechController()
    private let feedback = FeedbackController()
    private var planner = SpeechPlanner()
    private var recents = RecentEmoji()
    private var heightConstraint: NSLayoutConstraint?
    private var searchExtra: CGFloat = 0
    private var observers: [NSObjectProtocol] = []

    // MARK: Life cycle

    override func viewDidLoad() {
        super.viewDidLoad()
        page.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(page)
        let height = view.heightAnchor.constraint(equalToConstant: 260)
        height.priority = UILayoutPriority(999)
        heightConstraint = height
        NSLayoutConstraint.activate([
            height,
            page.topAnchor.constraint(equalTo: view.topAnchor),
            page.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            page.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        wire()
        apply(loadSettings())
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (controller: EmojiKeyboardViewController, _) in
            controller.apply(controller.settings)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply(loadSettings())
        // Recents saved by an earlier session, read once per appearance.
        if let store = RecentEmojiStore.shared() { recents = mergedRecents(saved: store.load()) }
        showRecents()
        let names: [Notification.Name] = [UIAccessibility.boldTextStatusDidChangeNotification]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.apply(self?.settings ?? KeyboardSettings()) }
            }
        }
        ensureEmojiLoaded()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateHeight()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        page.cancelTimers()
        speech.stop()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.updateHeight() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateFrames()
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        sections = []
        emojiLoaded = false
        emojiLoading = false
        reloadPage()
    }

    // MARK: Setup

    private func wire() {
        page.onEmoji = { [weak self] item, fromRecents in self?.insert(item, fromRecents: fromRecents) }
        page.onSpeak = { [weak self] word in
            guard self?.settings.speech.speaksCharacters == true else { return }
            self?.speech.speak([Utterance(word)])
        }
        page.onDelete = { [weak self] in
            self?.feedback.play(.delete)
            self?.delete(step: .character)
        }
        page.onRepeatDelete = { [weak self] tick in self?.delete(step: tick.step) }
        page.onReturn = { [weak self] in
            self?.feedback.play(.returnKey)
            self?.textDocumentProxy.insertText("\n")
        }
        page.onSearchChanged = { [weak self] open in
            self?.searchExtra = open ? self?.searchExtraHeight() ?? 0 : 0
            self?.updateHeight()
        }
        page.globeButton.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

    private func loadSettings() -> KeyboardSettings {
        guard let store = SettingsStore.shared() else { return KeyboardSettings() }
        do { return try store.load() ?? KeyboardSettings() } catch { return KeyboardSettings() }
    }

    private func apply(_ loaded: KeyboardSettings) {
        settings = loaded
        let base = loaded.theme(isDark: traitCollection.userInterfaceStyle == .dark)
        theme = UIAccessibility.isBoldTextEnabled ? base.boldened() : base
        view.backgroundColor = UIColor(theme.keyboardBackground)
        planner.settings = loaded.speech
        speech.settings = loaded.speech
        feedback.playsSounds = loaded.typing.keySounds
        feedback.vibrates = loaded.typing.haptics
        feedback.hasFullAccess = hasFullAccess
        page.showsGlobe = needsInputModeSwitchKey
        page.returnLabel = "⏎"
        page.returnSpokenName = ReturnKeyLabel.spokenName(for: textDocumentProxy.returnKeyType)
        reloadPage()
        updateHeight()
    }

    private func reloadPage() {
        let all = EmojiRules.sections(favourites: settings.favoriteEmoji.emoji, categories: sections)
        page.configure(sections: all, theme: theme, emojiSize: settings.typing.emojiSize,
                       searchSize: settings.typing.emojiSearchSize, typing: settings.typing)
        showRecents()
    }

    /// The emoji list loads when the keyboard first appears, away from the main thread.
    private func ensureEmojiLoaded() {
        guard !emojiLoaded, !emojiLoading else { return }
        emojiLoading = true
        EmojiSource.load { [weak self] loaded in
            guard let self, emojiLoading else { return }
            sections = loaded
            emojiLoaded = true
            emojiLoading = false
            reloadPage()
        }
    }

    // MARK: Size

    private var screenSize: CGSize {
        if let size = view.window?.windowScene?.screen.bounds.size { return size }
        let width = view.bounds.width > 0 ? view.bounds.width : 393
        return width > 600 ? CGSize(width: width, height: 1024) : CGSize(width: width, height: 852)
    }

    private var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }

    private var baseHeight: CGFloat {
        KeyboardSizing.emojiHeight(screen: screenSize, fraction: settings.typing.emojiKeyboardHeightFraction, isPad: isPad)
    }

    private var letterLayout: KeyboardLayout {
        KeyboardLayout.layout(for: .letters, arrangement: settings.typing.arrangement) ?? .letters
    }

    /// The height of the room the main keyboard's letters page has, so the keys here line up with it.
    private var lettersHeight: CGFloat {
        let typing = settings.typing
        let rows = letterLayout.rows.count + (typing.showsNumberRow ? 1 : 0)
        let total = KeyboardSizing.height(screen: screenSize, fraction: typing.heightFraction, isPad: isPad,
                                          rows: rows, stripShown: typing.showsPreviewStrip)
        return total - KeyboardSizing.stripHeight(total: total, shown: typing.showsPreviewStrip)
    }

    private func searchExtraHeight() -> CGFloat {
        EmojiSearchLayout.extraHeight(lettersHeight: lettersHeight, currentHeight: baseHeight,
                                      screenHeight: screenSize.height, emojiSize: CGFloat(settings.typing.emojiSearchSize))
    }

    private func updateHeight() {
        heightConstraint?.constant = baseHeight + searchExtra
    }

    /// Delete, the globe and return sit where the letters page has them, measured from the bottom edge.
    private func updateFrames() {
        let typing = settings.typing
        let height = view.bounds.height
        guard height > 0 else { return }
        let size = CGSize(width: view.bounds.width, height: min(lettersHeight, height))
        page.keyFrames = PageKeyFrames.make(letters: letterLayout, size: size, spacing: theme.keySpacing,
                                            showsNumberRow: typing.showsNumberRow, numberRowGap: theme.numberRowGap,
                                            pageHeight: height)
    }

    // MARK: Typing

    private func insert(_ item: EmojiItem, fromRecents: Bool) {
        feedback.play(.letter)
        speech.speak(planner.insertedItem(item.text, name: item.name))
        textDocumentProxy.insertText(item.text)
        recents.use(item.text)
        saveRecents()
        // The column keeps its order while the person taps in it, and updates the next time.
        if !fromRecents { showRecents() }
    }

    private func delete(step: DeleteStep) {
        let proxy = textDocumentProxy
        let before = proxy.documentContextBeforeInput
        guard proxy.hasText else { return }
        if step == .word, let before, !before.isEmpty {
            let span = DeleteRules.wordSpan(before: before)
            guard !span.isEmpty else { return }
            speech.speak(planner.deletedText(span))
            for _ in span { proxy.deleteBackward() }
        } else {
            speech.speak(planner.deletedBackward(contextBefore: before))
            proxy.deleteBackward()
        }
    }

    // MARK: Recents

    /// With Full Access they are kept in the shared container, so they survive. Without it, in memory only.
    private func saveRecents() {
        guard hasFullAccess, let store = RecentEmojiStore.shared() else { return }
        // Merge with the file first, so two keyboards or sessions don't overwrite each other.
        var merged = mergedRecents(saved: store.load())
        merged.use(recents.emoji.first ?? "")
        try? store.save(merged)
    }

    private func mergedRecents(saved: RecentEmoji) -> RecentEmoji {
        // This session's own list is newest, then whatever was saved.
        var combined = RecentEmoji(saved.emoji)
        for item in recents.emoji.reversed() { combined.use(item) }
        return combined
    }

    private func showRecents() {
        let known = Dictionary(sections.flatMap(\.items).map { ($0.text, $0) }, uniquingKeysWith: { first, _ in first })
        page.setRecents(recents.emoji.map { known[$0] ?? EmojiItem(text: $0, name: EmojiRules.fallbackName(for: $0)) })
    }
}
