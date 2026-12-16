import KeyboardCore
import KeyboardUI
import UIKit

/// Keeps every subview the size of itself.
private final class FillView: UIView {
    var onLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        for view in subviews { view.frame = bounds }
        onLayout?()
    }
}

final class KeyboardViewController: UIInputViewController, TouchControllerDelegate {
    private var settings = KeyboardSettings()
    private var theme = Theme.starters[0]
    private var emojiSections: [EmojiSection] = []
    private var emojiLoaded = false
    private var emojiLoading = false
    private var lexiconRequested = false
    private var themeOverride: (active: UUID?, dark: UUID?) = (nil, nil)
    private var cachedNeighbors: (key: [String], map: [Character: Set<Character>])?

    private lazy var text = TextController(proxyProvider: { [unowned self] in self.textDocumentProxy })
    private let touches = TouchController()
    private let speech = SpeechController()
    private let feedback = FeedbackController()
    private let words = WordStore()

    private let strip = PreviewStripView()
    private let content = FillView()
    private let keyGrid = KeyGridView()
    private let surface = TouchSurfaceView()
    private let emojiPage = EmojiPageView()
    private let savedPage = SavedTextPageView()
    private let toolsPage = ToolsPageView()
    private let popup = KeyPopupView()
    private let choices = ChoiceOverlayView()

    private var heightConstraint: NSLayoutConstraint?
    private var stripHeightConstraint: NSLayoutConstraint?
    private var shownPage = KeyboardPage.letters
    private var choiceValues: [String] = []
    private var observers: [NSObjectProtocol] = []

    // MARK: Life cycle

    override func viewDidLoad() {
        super.viewDidLoad()
        [strip, content].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        [keyGrid, surface, emojiPage, savedPage, toolsPage, choices].forEach(content.addSubview)
        // The bubble lives above the strip and the keys, not inside `content`, which resizes every
        // subview to fill itself. That used to stretch the bubble over the whole keyboard.
        view.addSubview(popup)
        let height = view.heightAnchor.constraint(equalToConstant: 260)
        height.priority = UILayoutPriority(999)
        let stripHeight = strip.heightAnchor.constraint(equalToConstant: 0)
        heightConstraint = height
        stripHeightConstraint = stripHeight
        NSLayoutConstraint.activate([
            height, stripHeight,
            strip.topAnchor.constraint(equalTo: view.topAnchor),
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.topAnchor.constraint(equalTo: strip.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        content.onLayout = { [weak self] in self?.updateDeleteFrames() }
        wire()
        apply(loadSettings())
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (controller: KeyboardViewController, _) in
            controller.apply(controller.settings)
        }
        requestLexiconOnce()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply(loadSettings())
        text.externalChange(force: true)
        refreshState()
        let center = NotificationCenter.default
        let names: [Notification.Name] = [UIAccessibility.boldTextStatusDidChangeNotification]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.apply(self?.settings ?? KeyboardSettings()) }
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateHeight()
        releaseEdgeTouches()
        if settings.typing.allowsSwipe || settings.typing.autocorrect { words.warmUp() }
    }

    /// iOS holds back touches near the screen's left and right edges while its own edge gestures decide
    /// whether to take them. That made q, p, a and l feel dead, and their bubble never appeared. Asking
    /// the window's recognizers not to delay touches lets the edge keys behave like the others.
    /// This needs checking on a real phone.
    private func releaseEdgeTouches() {
        for recognizer in view.window?.gestureRecognizers ?? [] {
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        stopEverything()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        touches.cancelAll()
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.updateHeight() }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        words.unload()
        emojiSections = []
        emojiLoaded = false
        emojiLoading = false
        reloadEmoji()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        text.externalChange()
        text.contextUpdated()
        refreshState()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        text.externalChange()
        text.contextUpdated()
    }

    private func stopEverything() {
        touches.cancelAll()
        speech.stop()
        choices.hide()
        surface.hideTrail()
        emojiPage.cancelTimers()
        savedPage.cancelTimers()
        toolsPage.cancelTimers()
        popup.hide()
        strip.setKey(nil)
    }

    // MARK: Setup

    private func wire() {
        text.onSpeak = { [weak self] in self?.speech.speak($0) }
        text.onChange = { [weak self] in self?.refreshState() }
        text.onNextKeyboard = { [weak self] in self?.advanceToNextInputMode() }
        text.correctorProvider = { [weak self] in self?.words.readyCorrector() }
        text.neighborsProvider = { [weak self] in self?.neighbors() ?? [:] }
        touches.delegate = self
        touches.geometryProvider = { [weak self] in
            self?.keyGrid.geometry ?? KeyboardGeometry(layout: .letters, size: .zero, spacing: 0)
        }
        surface.controller = touches
        surface.onLayout = { [weak self] in self?.syncAccessibility() }
        strip.onButton = { [weak self] index in
            guard let self else { return }
            feedback.play(.letter)
            if text.correction != nil { text.restoreOriginal() } else { text.chooseAlternative(at: index) }
        }
        emojiPage.onSpeak = { [weak self] word in
            guard self?.settings.speech.speaksCharacters == true else { return }
            self?.speech.speak([Utterance(word)])
        }
        text.onEdge = { [weak self] in self?.reachedEdge() }
        text.onRepeatDeleted = { [weak self] in self?.feedback.play(.delete) }
        toolsPage.onMove = { [weak self] move, repeating in
            self?.feedback.play(.other)
            self?.text.move(move, repeating: repeating)
        }
        toolsPage.onReadSentence = { [weak self] in self?.read(all: false) }
        toolsPage.onReadAll = { [weak self] in self?.read(all: true) }
        toolsPage.onSavedText = { [weak self] in self?.openSavedText() }
        toolsPage.onTheme = { [weak self] id in self?.chooseTheme(id) }
        choices.onSelect = { [weak self] index in self?.selectChoice(index) }
        choices.onDismiss = { [weak self] in self?.choices.hide() }
        emojiPage.onEmoji = { [weak self] item in
            self?.feedback.play(.letter)
            self?.text.insertItem(item.text, name: item.name)
        }
        savedPage.onSelect = { [weak self] item in
            self?.feedback.play(.letter)
            self?.text.insertItem(item.text, name: item.name)
        }
        for bar in [emojiPage.bar, savedPage.bar, toolsPage.bar] {
            bar.onBack = { [weak self] in self?.text.show(page: .letters) }
            bar.onDelete = { [weak self] in
                self?.feedback.play(.delete)
                self?.text.deleteBackward()
            }
            bar.onRepeatDelete = { [weak self] tick in self?.text.repeatDelete(tick.step, isFirst: tick.isFirst) }
            bar.nextKeyboardButton.addTarget(self, action: #selector(handleInputModeList(from:with:)),
                                             for: .allTouchEvents)
        }
    }

    private func loadSettings() -> KeyboardSettings {
        guard let store = SettingsStore.shared() else { return KeyboardSettings() }
        do { return try store.load() ?? KeyboardSettings() } catch { return KeyboardSettings() }
    }

    private func apply(_ loaded: KeyboardSettings) {
        var settings = loaded
        if let id = themeOverride.active, settings.themes.contains(where: { $0.id == id }) { settings.activeThemeID = id }
        if let id = themeOverride.dark, settings.themes.contains(where: { $0.id == id }) { settings.darkThemeID = id }
        self.settings = settings
        let base = settings.theme(isDark: traitCollection.userInterfaceStyle == .dark)
        theme = UIAccessibility.isBoldTextEnabled ? base.boldened() : base
        let typing = settings.typing
        view.backgroundColor = UIColor(theme.keyboardBackground)
        keyGrid.theme = theme
        keyGrid.spacing = theme.keySpacing
        keyGrid.lettersLayout = letterLayout
        keyGrid.showsNumberRow = typing.showsNumberRow
        keyGrid.labelCase = typing.labelCase
        touches.policy = TouchPolicy(typing)
        text.settings = settings
        speech.settings = settings.speech
        speech.directTouch = typing.directTouchWithVoiceOver
        surface.setDirectTouch(typing.directTouchWithVoiceOver)
        feedback.playsSounds = typing.keySounds
        feedback.vibrates = typing.haptics
        feedback.hasFullAccess = hasFullAccess
        strip.apply(theme: theme)
        strip.isHidden = !typing.showsPreviewStrip
        for bar in [emojiPage.bar, savedPage.bar, toolsPage.bar] { bar.policy = TouchPolicy(typing) }
        reloadEmoji()
        savedPage.configure(items: settings.savedText, theme: theme)
        toolsPage.configure(themes: settings.themes, currentID: theme.id, theme: theme, policy: TouchPolicy(typing))
        cachedNeighbors = nil
        updateHeight()
        content.setNeedsLayout()
        refreshState()
    }

    private func reloadEmoji() {
        let sections = EmojiRules.sections(favourites: settings.favoriteEmoji.emoji, categories: emojiSections)
        emojiPage.configure(sections: sections, theme: theme, emojiSize: settings.typing.emojiSize,
                            typing: settings.typing)
    }

    /// The emoji list loads the first time the emoji page opens, away from the main thread.
    private func ensureEmojiLoaded() {
        guard !emojiLoaded, !emojiLoading else { return }
        emojiLoading = true
        EmojiSource.load { [weak self] sections in
            guard let self, emojiLoading else { return }
            emojiSections = sections
            emojiLoaded = true
            emojiLoading = false
            reloadEmoji()
        }
    }

    private var screenSize: CGSize {
        if let size = view.window?.windowScene?.screen.bounds.size { return size }
        let width = view.bounds.width > 0 ? view.bounds.width : 393
        return width > 600 ? CGSize(width: width, height: 1024) : CGSize(width: width, height: 852)
    }

    private var letterLayout: KeyboardLayout {
        KeyboardLayout.layout(for: .letters, arrangement: settings.typing.arrangement) ?? .letters
    }

    /// The More, emoji and saved text pages put delete, ABC and the globe where the letters page has
    /// them. The frames come from the same geometry, so they follow the number row, spacing, wide
    /// layout and screen.
    private func updateDeleteFrames() {
        let typing = settings.typing
        let frames = PageKeyFrames.make(letters: letterLayout, size: content.bounds.size, spacing: theme.keySpacing,
                                        showsNumberRow: typing.showsNumberRow, numberRowGap: theme.numberRowGap)
        toolsPage.keyFrames = frames
        emojiPage.keyFrames = frames
        savedPage.keyFrames = frames
        // The numbers page drops its extra symbol row when the keyboard is too short for it.
        if text.page == .numbers, let numbers = pageLayout(.numbers) { keyGrid.layout = numbers }
    }

    /// Letters rows, with the number row if it is on.
    private var letterRowCount: Int { letterLayout.rows.count + (settings.typing.showsNumberRow ? 1 : 0) }

    private func pageLayout(_ page: KeyboardPage) -> KeyboardLayout? {
        guard page == .numbers else { return KeyboardLayout.layout(for: page, arrangement: settings.typing.arrangement) }
        let rowHeight = content.bounds.height / Double(max(letterRowCount, 1))
        // Before the first layout there is no height yet, so the full page is used.
        return content.bounds.height > 0 ? KeyboardLayout.numbersLayout(letterRowHeight: rowHeight) : .numbers
    }

    private func updateHeight() {
        let rows = letterRowCount
        let total = KeyboardSizing.height(screen: screenSize, fraction: settings.typing.heightFraction,
                                          isPad: traitCollection.userInterfaceIdiom == .pad, rows: rows,
                                          stripShown: settings.typing.showsPreviewStrip)
        heightConstraint?.constant = total
        stripHeightConstraint?.constant = KeyboardSizing.stripHeight(total: total,
                                                                     shown: settings.typing.showsPreviewStrip)
    }

    // MARK: State

    private func refreshState() {
        let page = text.page
        if page != shownPage {
            touches.cancelAll()
            choices.hide()
            emojiPage.cancelTimers()
            savedPage.cancelTimers()
            toolsPage.cancelTimers()
            popup.hide()
            if page == .emoji { ensureEmojiLoaded() }
            shownPage = page
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
        let layout = pageLayout(page)
        touches.holdOpensSavedText = page == .letters
        if let layout { keyGrid.layout = layout }
        keyGrid.isHidden = layout == nil
        surface.isHidden = layout == nil
        emojiPage.isHidden = page != .emoji
        savedPage.isHidden = page != .savedText
        toolsPage.isHidden = page != .tools
        keyGrid.hiddenKeyIDs = needsInputModeSwitchKey ? [] : ["nextKeyboard"]
        for bar in [emojiPage.bar, savedPage.bar, toolsPage.bar] { bar.showsNextKeyboard = needsInputModeSwitchKey }
        keyGrid.returnLabel = ReturnKeyLabel.spokenName(for: textDocumentProxy.returnKeyType)
        switch text.shift.mode {
        case .off: keyGrid.shiftState = .off
        case .on: keyGrid.shiftState = .on
        case .locked: keyGrid.shiftState = .locked
        }
        strip.setWord(text.currentWord)
        if let correction = text.correction {
            strip.setButtons([correction.typed], hint: "Brings back the word you typed")
        } else {
            strip.setButtons(text.alternatives, hint: "Replaces the word")
        }
        syncAccessibility()
    }

    private func syncAccessibility() {
        guard !surface.isHidden else { return }
        // The surface and the grid share one frame, but make sure the grid has measured itself first.
        keyGrid.layoutIfNeeded()
        let mode = text.shift.mode
        let infos = keyGrid.geometry.keys.map { placed -> TouchSurfaceView.KeyInfo in
            let key = placed.key
            switch key.action {
            case .character(let letter) where TouchRules.isLetter(key):
                return .init(placed: placed, label: mode == .off ? letter : letter.uppercased(),
                             value: nil, spellsOut: true)
            case .shift:
                return .init(placed: placed, label: "shift",
                             value: mode == .off ? "off" : mode == .on ? "on" : "caps lock", spellsOut: false)
            case .returnKey:
                return .init(placed: placed, label: keyGrid.returnLabel ?? "Return", value: nil, spellsOut: false)
            case .page(.tools):
                return .init(placed: placed, label: key.spokenName, value: nil, spellsOut: false,
                             offersLastWord: true)
            case .page(.numbers) where text.page == .letters:
                return .init(placed: placed, label: key.spokenName, value: nil, spellsOut: false,
                             offersSavedText: true)
            default:
                return .init(placed: placed, label: key.spokenName, value: nil, spellsOut: false)
            }
        }
        surface.setKeys(infos, spacing: CGFloat(theme.keySpacing),
                        onActivate: { [weak self] placed in self?.touchCommit(placed) },
                        onSpeakLastWord: { @MainActor @Sendable [weak self] in self?.speakLastWord() },
                        onOpenSavedText: { @MainActor @Sendable [weak self] in self?.openSavedText() })
    }

    private func spokenName(for key: PlacedKey) -> String {
        switch key.key.action {
        case .character(let letter) where TouchRules.isLetter(key.key):
            return CharacterNames.spokenName(for: text.shift.cased(letter))
        case .shift:
            return text.shift.mode == .off ? "shift" : text.shift.mode == .on ? "shift on" : "caps lock"
        case .returnKey:
            return keyGrid.returnLabel ?? "Return"
        default:
            return key.key.spokenName
        }
    }

    // MARK: Features

    private var isReading = false

    /// Read sentence and Read all always speak. Tapping again while it reads stops it.
    private func read(all: Bool) {
        if isReading, speech.isBusy {
            speech.stopSpeaking()
            isReading = false
            return
        }
        guard let body = text.textToRead(all: all) else {
            isReading = false
            speech.speak([Utterance("no text available")], force: true)
            return
        }
        isReading = true
        speech.speak([Utterance(body)], force: true)
    }

    /// Applies the look at once. With Full Access it is saved by changing only that one id in a
    /// fresh copy of the file. Without it the choice lasts until the keyboard closes.
    private func chooseTheme(_ id: UUID) {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let usesDarkSlot = isDark && settings.darkThemeID != nil
        if usesDarkSlot { themeOverride.dark = id } else { themeOverride.active = id }
        apply(settings)
        guard hasFullAccess, let store = SettingsStore.shared() else { return }
        do {
            guard var fresh = try store.load(), fresh.themes.contains(where: { $0.id == id }) else { return }
            if usesDarkSlot { fresh.darkThemeID = id } else { fresh.activeThemeID = id }
            try store.save(fresh)
            if usesDarkSlot { themeOverride.dark = nil } else { themeOverride.active = nil }
        } catch {
            return
        }
    }

    /// Letters next to each letter, worked out from the real key frames.
    private func neighbors() -> [Character: Set<Character>] {
        let size = keyGrid.bounds.size
        let typing = settings.typing
        let key = [String(describing: size), typing.arrangement.rawValue, "\(theme.keySpacing)", "\(typing.showsNumberRow)",
                   "\(theme.numberRowGap)"]
        if let cachedNeighbors, cachedNeighbors.key == key { return cachedNeighbors.map }
        let geometry = KeyboardGeometry(layout: letterLayout, size: size, spacing: theme.keySpacing,
                                        showsNumberRow: typing.showsNumberRow, numberRowGap: theme.numberRowGap)
        var frames: [Character: CGRect] = [:]
        for placed in geometry.keys where TouchRules.isLetter(placed.key) {
            if case .character(let letter) = placed.key.action, let character = letter.first {
                frames[character] = placed.frame
            }
        }
        let map = NeighborMap.make(frames: frames)
        cachedNeighbors = (key, map)
        return map
    }

    /// Asked once. The person's own replacements and names are never autocorrected.
    private func requestLexiconOnce() {
        guard !lexiconRequested else { return }
        lexiconRequested = true
        // iOS may answer on a background thread. Without @Sendable this closure counts as
        // main-thread code, and Swift stops the keyboard.
        requestSupplementaryLexicon { @Sendable [weak self] lexicon in
            Task { @MainActor in
                var entries: [String: String] = [:]
                for entry in lexicon.entries { entries[entry.userInput.lowercased()] = entry.documentText }
                self?.text.lexicon = LexiconIndex(entries: entries)
            }
        }
    }

    // MARK: TouchControllerDelegate

    func touchPressed(_ keyIDs: Set<String>, focus: PlacedKey?, popup key: PlacedKey?) {
        keyGrid.pressedKeyIDs = keyIDs
        strip.setKey(focus.map { keyGrid.label(for: $0.key) })
        if settings.typing.showsKeyPopup, let key, case .character = key.key.action, !choices.isShowing {
            popup.show(text: keyGrid.label(for: key.key), style: theme.style(for: key.key, at: key.position),
                       keyFrame: view.convert(key.frame, from: surface), in: view.bounds,
                       over: theme.keyboardBackground, size: theme.bubbleSize)
        } else {
            popup.hide()
        }
    }

    func touchAnnounce(_ key: PlacedKey) {
        // With direct touch VoiceOver is silent, so exploring always says the key under the finger.
        let directTouch = settings.typing.directTouchWithVoiceOver && UIAccessibility.isVoiceOverRunning
        let always = settings.speech.alwaysSpeaks(key.key, at: key.position)
        guard settings.speech.speaksCharacters || directTouch || always else { return }
        speech.speak([Utterance(spokenName(for: key))])
    }

    func touchCommit(_ key: PlacedKey) {
        feedback.play(FeedbackKind(key.key.action))
        text.perform(key.key)
    }

    func touchRepeatDelete(_ tick: RepeatTick) {
        // The haptic comes from the text controller, and only when something was really deleted.
        text.repeatDelete(tick.step, isFirst: tick.isFirst)
    }

    /// Delete or a cursor move hit the start or end of the text: stop repeating, buzz once.
    private func reachedEdge() {
        touches.stopRepeating()
        for bar in [emojiPage.bar, savedPage.bar, toolsPage.bar] { bar.stopRepeating() }
        toolsPage.stopRepeating()
        feedback.play(.end)
    }

    func touchSwipe(_ points: [CGPoint], finished: Bool) {
        guard finished else {
            surface.showTrail(points, width: CGFloat(settings.typing.swipeTrailWidth),
                              color: UIColor(theme.base.text), edge: UIColor(theme.base.text.bestTextColor))
            return
        }
        surface.hideTrail()
        guard points.count > 1 else { return }
        feedback.play(.letter)
        let previousWord = text.previousWordForSwipe()
        let slot = text.reserveSwipe()
        let geometry = keyGrid.geometry
        // The decoder compares the path with the key centres, so both must use the grid's space.
        // The surface and the grid share one frame today, and converting keeps it true if they stop.
        let points = points.map { surface.convert($0, to: keyGrid) }
        // Key pitch (key plus gap) matches the distance between key centres the decoder was tuned on.
        words.decode(path: points, letterCenters: geometry.letterCenters,
                     keyWidth: Double(geometry.letterKeyWidth) + theme.keySpacing, limit: 4,
                     previousWord: previousWord) { [weak self] candidates in
            self?.text.completeSwipe(slot, candidates: candidates)
        }
    }

    func touchSwipeCancelled() {
        surface.hideTrail()
    }

    func touchCursorBegan() {
        feedback.play(.other)
        text.slideBegan()
    }

    func touchCursorMoved(by offset: Int) {
        text.slide(by: offset)
    }

    func touchChoices(for key: PlacedKey) {
        guard case .character(let letter) = key.key.action else { return }
        choiceValues = Accents.choices(for: text.shift.cased(letter))
        guard !choiceValues.isEmpty else { return }
        feedback.play(.other)
        choices.show(choices: choiceValues, names: choiceValues.map { CharacterNames.spokenName(for: $0) },
                     theme: theme, fontSize: max(content.bounds.height * 0.2, 32))
    }

    func touchChoiceMoved(to point: CGPoint) {
        choices.highlight(at: choices.convert(point, from: surface))
    }

    func touchChoiceLifted(at point: CGPoint) {
        if let index = choices.index(at: choices.convert(point, from: surface)) {
            choices.choose(index)
        }
    }

    func touchChoiceCancelled() {
        choices.hide()
    }

    func touchSpeakLastWord() {
        speakLastWord()
    }

    func touchOpenSavedText() {
        openSavedText()
    }

    private func openSavedText() {
        feedback.play(.other)
        text.show(page: .savedText)
    }

    /// Works whether or not speech of words is on. Like all speech, it needs Full Access.
    private func speakLastWord() {
        feedback.play(.other)
        let word = text.lastWordBeforeCursor()
        speech.speak([Utterance(word.isEmpty ? "no word" : word)], force: true)
    }

    func touchGlobe(from view: UIView, event: UIEvent) {
        handleInputModeList(from: view, with: event)
    }

    private func selectChoice(_ index: Int) {
        guard choiceValues.indices.contains(index) else { return }
        choices.hide()
        feedback.play(.letter)
        text.type(choiceValues[index])
    }
}
