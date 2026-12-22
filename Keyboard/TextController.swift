import KeyboardCore
import UIKit

extension CapitalsRule {
    init(_ type: UITextAutocapitalizationType?) {
        switch type {
        case .words: self = .words
        case .sentences: self = .sentences
        case .allCharacters: self = .allCharacters
        default: self = .none
        }
    }
}

/// Edits the text field and keeps the typing state: shift, page, the last swiped word and
/// the last correction. Every edit goes through one queue, so a swipe still being decoded
/// never lets later keys land before it.
@MainActor
final class TextController {
    struct SwipeRecord {
        var word: String
        /// Lower case, best first, as the decoder gave them.
        var candidates: [String]
        var chosen: Int
        var mode: ShiftModel.Mode
    }

    struct CorrectionRecord: Equatable {
        let typed: String
        let corrected: String
        /// What finished the word: a space, return or punctuation.
        let trigger: String
    }

    struct AcceptedSuggestion: Equatable {
        let word: String
        /// The letters that were typed before the tap. Empty for a next word.
        let typed: String
    }

    private struct ContextSnapshot: Equatable {
        var before: String?
        var after: String?
    }

    private enum PendingMove {
        case named(CursorMove, repeating: Bool)
        case slide(Int)
    }

    var proxyProvider: () -> UITextDocumentProxy
    var settings = KeyboardSettings() {
        didSet {
            planner.settings = settings.speech
            if !settings.suggestions.enabled, !suggestions.isEmpty { suggestions = [] }
        }
    }
    var onSpeak: (([Utterance]) -> Void)?
    /// Autocorrect or a personal typo fix changed a word.
    var onCorrected: (() -> Void)?
    var onChange: (() -> Void)?
    var onNextKeyboard: (() -> Void)?
    /// Delete or a cursor move ran into the start or end of the text. Called once, so the caller
    /// can stop repeating and play the "end" feedback.
    var onEdge: (() -> Void)?
    /// A repeating delete really removed something, so the caller can give its haptic.
    var onRepeatDeleted: (() -> Void)?
    /// Nil until the word list has loaded. Asking for it starts the load.
    var correctorProvider: () -> Autocorrector? = { nil }
    var personalProvider: () -> PersonalCorrections? = { nil }
    var neighborsProvider: () -> [Character: Set<Character>] = { [:] }
    var lexicon = LexiconIndex()
    /// Nil until the suggestion index is ready. Only asked when suggestions are on.
    var suggesterProvider: () -> WordSuggester? = { nil }

    private(set) var planner = SpeechPlanner()
    private(set) var shift = ShiftModel()
    private(set) var page = KeyboardPage.letters
    private(set) var swipe: SwipeRecord?
    private(set) var correction: CorrectionRecord?
    /// Words offered in the strip, in the case they will be typed. Empty when suggestions are off.
    private(set) var suggestions: [String] = []
    private(set) var accepted: AcceptedSuggestion?
    private var suggestionPartial = ""

    private var queue = OrderedQueue<@MainActor () -> Void>()
    private var tracker = OwnEditTracker()
    /// The last few characters before the cursor, kept by us. Nil means unknown.
    private var tail: String?
    private var lastWasSpace = false
    private var lastSpaceTime: TimeInterval = 0
    private var wordIsSwiped = false
    /// The word at the cursor came from saved text or paste, so autocorrect must leave it alone.
    private var wordIsItem = false
    /// Swiped words deleted straight after they were typed, so the next swipe can avoid them.
    private var rejected: [String] = []
    /// The word's first letter was capitalised with shift the person pressed.
    private var wordIsName = false
    private var restored: Set<String> = []
    private var lastMoveSnapshot: ContextSnapshot?
    private var lastMoveTime: TimeInterval = 0
    private var deferredMove: PendingMove?
    private var deleteView: (observed: String?, expected: String?, time: TimeInterval)?
    private var stuck: (snapshot: ContextSnapshot, since: TimeInterval)?
    private var startReported = false
    private var moveEdgeReported = false
    private var slideEdgeReported = false
    private let moveTimer = HoldTimer()
    private static let tailLength = 12
    private static let moveWait: TimeInterval = 0.25

    init(proxyProvider: @escaping () -> UITextDocumentProxy) {
        self.proxyProvider = proxyProvider
    }

    private var proxy: UITextDocumentProxy { proxyProvider() }

    private func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }

    // MARK: Entry points

    func perform(_ key: Key) {
        enqueue { [self] in run(key) }
    }

    func deleteBackward() {
        enqueue { [self] in performDelete() }
    }

    /// One repeat of a held delete. A character at a time, or a word once the hold is long enough.
    /// At the start of the text it removes nothing, says nothing and reports the edge once.
    func repeatDelete(_ step: DeleteStep, isFirst: Bool) {
        enqueue { [self] in
            if isFirst { startReported = false }
            guard !startReported else { return }
            performDelete(step: step, repeating: true)
        }
    }

    func type(_ text: String) {
        enqueue { [self] in typeCharacter(text) }
    }

    func insertItem(_ text: String, name: String) {
        enqueue { [self] in
            ensureTail()
            tracker.noteEdit(at: now())
            onSpeak?(planner.insertedItem(text, name: name))
            proxy.insertText(text)
            append(text)
            clearTransient()
            wordIsSwiped = false
            wordIsItem = text.last?.isWhitespace == false
            rejected = []
            lastWasSpace = false
            afterEdit()
        }
    }

    /// `repeating` is for a held arrow, which stops at the edge of the text.
    func move(_ move: CursorMove, repeating: Bool = false) {
        enqueue { [self] in requestMove(.named(move, repeating: repeating)) }
    }

    /// A new drag on the space bar starts, so reaching an edge can be told again.
    func slideBegan() {
        enqueue { [self] in slideEdgeReported = false }
    }

    /// Sliding on the space bar: a number of characters, negative for left.
    func slide(by offset: Int) {
        enqueue { [self] in requestMove(.slide(offset)) }
    }

    func show(page newPage: KeyboardPage) {
        enqueue { [self] in setPage(newPage) }
    }

    /// Reserve a place for a swipe that is still being decoded.
    func reserveSwipe() -> Int { queue.reserve() }

    func completeSwipe(_ slot: Int, candidates: [SwipeCandidate]) {
        queue.fill(slot) { [self] in insertSwipe(candidates.map(\.word)) }
        drain()
    }

    func chooseAlternative(at index: Int) {
        enqueue { [self] in swapSwipedWord(toAlternative: index) }
    }

    func chooseSuggestion(at index: Int) {
        enqueue { [self] in acceptSuggestion(at: index) }
    }

    /// Works the suggestions out again, for when the index has just finished loading.
    func refreshSuggestions() {
        updateSuggestions()
        onChange?()
    }

    /// Brings back the typed word after a correction.
    func restoreOriginal() {
        enqueue { [self] in
            if let record = correction { restore(record) }
        }
    }

    /// Call when the app moves the cursor or changes the field. Our own edits are ignored.
    func externalChange(force: Bool = false) {
        if force { restored = [] }
        if !force && tracker.isOwn(at: now()) { return }
        forgetPosition()
        refreshAutoCapitals()
        updateSuggestions()
        onChange?()
    }

    /// Call on every text or selection notification, so a waiting cursor move can go on.
    func contextUpdated() {
        guard deferredMove != nil, !contextIsStale() else { return }
        flushDeferredMove()
    }

    // MARK: Reading state

    var alternatives: [String] {
        guard let record = swipe else { return [] }
        return alternativeIndices(of: record).map { ShiftModel.cased(record.candidates[$0], mode: record.mode) }
    }

    var currentWord: String {
        if let tail {
            let word = SpeechPlanner.trailingWord(in: tail)
            if word.count < tail.count { return word }
        }
        return SpeechPlanner.trailingWord(in: proxy.documentContextBeforeInput ?? planner.typedBuffer)
    }

    /// The last word before the cursor, even after a space. Falls back to what was typed since
    /// the cursor last moved when the app hides its text. Empty when there is nothing to say.
    /// The word before the cursor, for guessing which word a swipe means. Nil at the start of a line.
    func previousWordForSwipe() -> String? {
        let before = proxy.documentContextBeforeInput ?? planner.typedBuffer
        guard let last = before.last, !last.isNewline else { return nil }
        let token = before.split(whereSeparator: \.isWhitespace).last.map(String.init)
        return token?.isEmpty == false ? token : nil
    }

    /// Words the next swipe is unlikely to mean. A swiped word that was kept ends the retry.
    func rejectedForSwipe() -> [String] {
        if swipe != nil { rejected = [] }
        return rejected
    }

    func lastWordBeforeCursor() -> String {
        let before = proxy.documentContextBeforeInput ?? tail ?? planner.typedBuffer
        return CursorMovement.lastWord(in: before)
    }

    /// The word the cursor is in or beside, from the text iOS shows.
    func wordAtCursor() -> String {
        let before = proxy.documentContextBeforeInput ?? tail ?? planner.typedBuffer
        return CursorMovement.wordAtCursor(before: before, after: proxy.documentContextAfterInput ?? "")
    }

    /// The sentence the cursor is in, from the text iOS shows.
    func sentenceAtCursor() -> String {
        let before = proxy.documentContextBeforeInput ?? tail ?? planner.typedBuffer
        return CursorMovement.sentenceAtCursor(before: before, after: proxy.documentContextAfterInput ?? "")
    }

    /// The sentence before the cursor, or all visible text, or the selection. Nil when there is none.
    func textToRead(all: Bool) -> String? {
        let proxy = self.proxy
        let before = proxy.documentContextBeforeInput ?? ""
        if all {
            if let selected = proxy.selectedText, !selected.isEmpty { return selected }
            let text = before + (proxy.documentContextAfterInput ?? "")
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
        }
        let sentence = CursorMovement.lastSentence(in: before)
        return sentence.isEmpty ? nil : sentence
    }

    // MARK: Queue

    private func enqueue(_ job: @escaping @MainActor () -> Void) {
        queue.append(job)
        drain()
    }

    private func drain() {
        for job in queue.takeReady() { job() }
    }

    // MARK: Keys

    private func run(_ key: Key) {
        switch key.action {
        case .character(let text):
            typeCharacter(text)
        case .space:
            typeSpace()
        case .backspace:
            performDelete()
        case .returnKey:
            let pending = autocorrectWord(trigger: "\n")
            // Return may have sent the message, so delete must not bring the typed word back.
            insert("\n", spokenFix: pending)
            afterEdit()
        case .shift:
            shift.tap(at: now())
            if settings.speech.speaksCharacters {
                onSpeak?([Utterance(shift.mode == .locked ? "caps lock" : shift.mode == .on ? "shift" : "shift off")])
            }
            onChange?()
        case .page(let target):
            setPage(target)
        case .nextKeyboard:
            onNextKeyboard?()
        }
    }

    private func setPage(_ newPage: KeyboardPage) {
        page = newPage
        refreshAutoCapitals()
        onChange?()
    }

    private func typeCharacter(_ text: String) {
        let isLetter = text.count == 1 && text.first?.isLetter == true
        if SwipeInsertion.needsSpaceBeforeTyped(text, afterSwipe: swipe != nil) { insertSpaceAfterSwipe() }
        if isLetter, SpeechPlanner.trailingWord(in: planner.typedBuffer).isEmpty { wordIsName = shift.isManual }
        let pending = AutocorrectRules.isTrigger(text) ? autocorrectWord(trigger: text) : nil
        insert(isLetter ? shift.cased(text) : text, spokenFix: pending)
        correction = pending.map { CorrectionRecord(typed: $0.typed, corrected: $0.corrected, trigger: text) }
        if isLetter { shift.typedLetter() }
        afterEdit()
    }

    private func typeSpace() {
        ensureTail()
        let previous = tail?.last
        let replaces = settings.typing.doubleSpacePeriod
            && DoubleSpace.shouldReplace(before: tail ?? "", lastWasSpace: lastWasSpace,
                                         elapsed: now() - lastSpaceTime)
        if replaces {
            let before = proxy.documentContextBeforeInput
            let withoutSpace = before.map { String($0.dropLast()) }
            _ = planner.deletedBackward(contextBefore: before)
            tracker.noteEdit(at: now())
            proxy.deleteBackward()
            onSpeak?(planner.inserted(".", contextBefore: withoutSpace))
            _ = planner.inserted(" ", contextBefore: withoutSpace.map { $0 + "." })
            proxy.insertText(". ")
            if var current = tail, !current.isEmpty { current.removeLast(); tail = current }
            append(". ")
            clearTransient()
        } else {
            let pending = autocorrectWord(trigger: " ")
            insert(" ", spokenFix: pending)
            correction = pending.map { CorrectionRecord(typed: $0.typed, corrected: $0.corrected, trigger: " ") }
        }
        lastWasSpace = true
        lastSpaceTime = now()
        if page == .numbers || page == .symbols,
           PageRules.pageAfterSpace(current: .symbolic, lastTyped: previous) != nil {
            page = .letters
        }
        afterEdit()
    }

    private func performDelete(step: DeleteStep = .character, repeating: Bool = false) {
        if let record = correction {
            if repeating { onRepeatDeleted?() }
            restore(record)
            return
        }
        if settings.typing.deleteRemovesSwipedWord, let record = accepted {
            if repeating { onRepeatDeleted?() }
            undoSuggestion(record)
            return
        }
        if let record = swipe { rejected.append(record.word) }
        if settings.typing.deleteRemovesSwipedWord, let record = swipe {
            if repeating { onRepeatDeleted?() }
            ensureTail()
            tracker.noteEdit(at: now())
            for _ in record.word { proxy.deleteBackward() }
            onSpeak?(planner.deletedWord(record.word))
            removeFromTail(record.word.count)
            clearTransient()
            lastWasSpace = false
            afterEdit()
            return
        }
        ensureTail()
        let observed = proxy.documentContextBeforeInput
        let before = believedBefore(observed: observed)
        if repeating, isAtStart(before: before) {
            startReported = true
            onEdge?()
            return
        }
        if repeating { onRepeatDeleted?() }
        var span = ""
        if step == .word {
            // Without any text to measure, a word delete falls back to one character.
            span = DeleteRules.wordSpan(before: (before?.isEmpty == false ? before : tail) ?? "")
        }
        tracker.noteEdit(at: now())
        if !span.isEmpty {
            for _ in span { proxy.deleteBackward() }
            onSpeak?(planner.deletedText(span))
            removeFromTail(span.count)
            noteDeleted(count: span.count, believed: before, observed: observed)
        } else {
            onSpeak?(planner.deletedBackward(contextBefore: before))
            proxy.deleteBackward()
            removeFromTail(1)
            noteDeleted(count: 1, believed: before, observed: observed)
        }
        clearTransient()
        lastWasSpace = false
        afterEdit()
    }

    /// The text before the cursor, allowing for iOS being a moment behind our own deletes.
    private func believedBefore(observed: String?) -> String? {
        if let view = deleteView, now() - view.time < Self.moveWait, observed == view.observed {
            return view.expected
        }
        return observed
    }

    private func noteDeleted(count: Int, believed: String?, observed: String?) {
        deleteView = (observed, believed.map { String($0.dropLast(count)) }, now())
    }

    /// True only when we are sure nothing is left before the cursor. Apps that hide their text
    /// never count, so holding delete still works there.
    private func isAtStart(before: String?) -> Bool {
        if let before, !before.isEmpty {
            stuck = nil
            return false
        }
        let proxy = self.proxy
        if !proxy.hasText { return true }
        // iOS sometimes shows nothing before the cursor at the start of a paragraph, so an empty
        // view alone proves nothing. If a delete changed nothing for a moment, there is no more.
        let snapshot = ContextSnapshot(before: before, after: proxy.documentContextAfterInput)
        guard snapshot.after?.isEmpty == false else { return false }
        if let current = stuck, current.snapshot == snapshot {
            return now() - current.since >= Self.moveWait
        }
        stuck = (snapshot, now())
        return false
    }

    /// Types text and says it. `spokenFix` swaps the typed word for the corrected one in what is said.
    /// Callers finish with `afterEdit()`.
    private func insert(_ text: String, spokenFix: (typed: String, corrected: String)? = nil) {
        ensureTail()
        tracker.noteEdit(at: now())
        var spoken = planner.inserted(text, contextBefore: proxy.documentContextBeforeInput)
        if let spokenFix {
            spoken = spoken.map { $0.text == spokenFix.typed ? Utterance(spokenFix.corrected, pitch: $0.pitch) : $0 }
        }
        // Speech starts first, from our own buffer. The edits to the text field below are calls into
        // iOS and can take a moment, and the person is waiting to hear the word.
        onSpeak?(spoken)
        if let spokenFix {
            onCorrected?()
            for _ in spokenFix.typed { proxy.deleteBackward() }
            proxy.insertText(spokenFix.corrected)
        }
        proxy.insertText(text)
        append(text)
        clearTransient()
        wordIsSwiped = false
        if text.last?.isWhitespace == true { wordIsItem = false }
        rejected = []
        lastWasSpace = false
    }

    /// The space a tapped letter needs after a swiped word. It says nothing itself.
    private func insertSpaceAfterSwipe() {
        ensureTail()
        tracker.noteEdit(at: now())
        _ = planner.inserted(" ", contextBefore: proxy.documentContextBeforeInput)
        proxy.insertText(" ")
        append(" ")
        clearTransient()
        wordIsSwiped = false
        lastWasSpace = false
    }

    // MARK: Autocorrect

    private var fieldAllowsAutocorrect: Bool {
        let proxy = self.proxy
        let blocked: Bool
        switch proxy.keyboardType ?? .default {
        case .emailAddress, .URL, .webSearch, .asciiCapableNumberPad, .numberPad, .decimalPad,
             .phonePad, .namePhonePad, .twitter:
            blocked = true
        default:
            blocked = false
        }
        return AutocorrectRules.allowsField(autocorrectionOff: proxy.autocorrectionType == .some(.no),
                                            keyboardBlocks: blocked,
                                            isSecure: proxy.isSecureTextEntry ?? false)
    }

    /// Works out the replacement for the word before the cursor when it is a tapped word that needs it,
    /// and updates our own record. The caller must pass the result to `insert`, which edits the field.
    private func autocorrectWord(trigger: String) -> (typed: String, corrected: String)? {
        guard settings.typing.autocorrect, AutocorrectRules.isTrigger(trigger),
              swipe == nil, !wordIsSwiped, !wordIsItem, fieldAllowsAutocorrect else { return nil }
        let proxy = self.proxy
        if proxy.documentContextAfterInput?.first?.isLetter == true { return nil }
        let typed = SpeechPlanner.trailingWord(in: planner.typedBuffer)
        guard !typed.isEmpty else { return nil }
        ensureTail()
        let recent = tail ?? ""
        guard recent.hasSuffix(String(typed.suffix(recent.count))) else { return nil }
        let corrector = correctorProvider()
        let neighbors = neighborsProvider()
        let personal = settings.typing.personalCorrections ? personalProvider() : nil
        guard let corrected = AutocorrectRules.correction(
            for: typed, restored: restored, lexicon: lexicon, isName: wordIsName,
            find: { corrector?.correction(for: $0, neighbors: neighbors, personal: personal) }) else { return nil }
        tracker.noteEdit(at: now())
        // The text field itself is changed by `insert`, after the word has been said.
        _ = planner.deletedWord(typed)
        _ = planner.insertedWord(corrected)
        removeFromTail(typed.count)
        append(corrected)
        return (typed, corrected)
    }

    private func restore(_ record: CorrectionRecord) {
        ensureTail()
        tracker.noteEdit(at: now())
        let removed = record.corrected + record.trigger
        for _ in removed { proxy.deleteBackward() }
        proxy.insertText(record.typed)
        _ = planner.deletedWord(removed)
        onSpeak?(planner.insertedWord(record.typed))
        removeFromTail(removed.count)
        append(record.typed)
        if restored.count > 30 { restored = [] }
        restored.insert(record.typed.lowercased())
        clearTransient()
        wordIsSwiped = false
        lastWasSpace = false
        afterEdit()
    }

    // MARK: Suggestions

    /// Looks up the words for what is before the cursor. Does nothing at all while suggestions are off.
    private func updateSuggestions() {
        func clear() {
            if !suggestions.isEmpty { suggestions = [] }
            suggestionPartial = ""
        }
        let options = settings.suggestions.clamped
        guard options.enabled else { return clear() }
        guard page == .letters, swipe == nil, correction == nil, !wordIsSwiped, !wordIsItem,
              fieldAllowsAutocorrect, proxy.documentContextAfterInput?.first?.isLetter != true else { return clear() }
        ensureTail()
        let before = tail ?? ""
        let partial = SuggestionRules.partialWord(in: before)
        if partial.isEmpty {
            guard options.suggestsNextWords, SuggestionRules.offersNextWords(after: before) else { return clear() }
        } else if partial.count != SpeechPlanner.trailingWord(in: before).count {
            return clear()
        }
        guard let suggester = suggesterProvider() else { return clear() }
        var previous = SuggestionRules.previousWord(before: partial, in: before)
        let mayBeCut = previous != nil && SuggestionRules.previousWordMayBeCut(in: before, tailLength: Self.tailLength)
        if (previous == nil || mayBeCut), before.count >= Self.tailLength {
            let full = proxy.documentContextBeforeInput ?? ""
            if full.hasSuffix(partial) { previous = SuggestionRules.previousWord(before: partial, in: full) }
        }
        let found = suggester.suggestions(partial: partial, previousWord: previous, limit: options.count,
                                          capitalizeFirst: shift.mode != .off, allCaps: shift.mode == .locked)
        suggestionPartial = partial
        if found != suggestions { suggestions = found }
    }

    private func acceptSuggestion(at index: Int) {
        guard suggestions.indices.contains(index) else { return }
        let word = suggestions[index]
        ensureTail()
        let partial = SuggestionRules.partialWord(in: tail ?? "")
        // The text changed since the words were worked out: do nothing rather than type the wrong thing.
        guard partial == suggestionPartial else { return }
        let edit = SuggestionRules.acceptance(typed: partial, word: word)
        tracker.noteEdit(at: now())
        for _ in 0..<edit.deleteCount { proxy.deleteBackward() }
        proxy.insertText(edit.insert)
        _ = planner.deletedWord(partial)
        onSpeak?(planner.insertedWord(word))
        _ = planner.inserted(" ", contextBefore: nil)
        removeFromTail(partial.count)
        append(edit.insert)
        shift.typedLetter()
        clearTransient()
        accepted = AcceptedSuggestion(word: word, typed: partial)
        wordIsSwiped = false
        wordIsItem = false
        rejected = []
        lastWasSpace = true
        lastSpaceTime = now()
        afterEdit()
    }

    /// Delete straight after a tapped suggestion: the word goes and what was typed comes back.
    private func undoSuggestion(_ record: AcceptedSuggestion) {
        ensureTail()
        let edit = SuggestionRules.undo(typed: record.typed, word: record.word)
        tracker.noteEdit(at: now())
        for _ in 0..<edit.deleteCount { proxy.deleteBackward() }
        if !edit.insert.isEmpty { proxy.insertText(edit.insert) }
        let removed = record.word + " "
        let spoken = planner.deletedWord(removed)
        if record.typed.isEmpty {
            onSpeak?(spoken)
        } else {
            onSpeak?(planner.insertedWord(record.typed))
            if restored.count > 30 { restored = [] }
            restored.insert(record.typed.lowercased())
        }
        removeFromTail(removed.count)
        append(edit.insert)
        clearTransient()
        wordIsSwiped = false
        lastWasSpace = false
        afterEdit()
    }

    // MARK: Swipe

    private func insertSwipe(_ words: [String]) {
        guard let best = words.first, !best.isEmpty else {
            if settings.speech.speaksWords { onSpeak?([Utterance("no match")]) }
            return
        }
        ensureTail()
        let leading = SwipeInsertion.needsLeadingSpace(before: tail, lastTyped: nil)
        let mode = shift.mode
        let shown = ShiftModel.cased(best, mode: mode)
        tracker.noteEdit(at: now())
        if leading { _ = planner.inserted(" ", contextBefore: proxy.documentContextBeforeInput) }
        proxy.insertText((leading ? " " : "") + shown)
        onSpeak?(planner.insertedWord(shown))
        append((leading ? " " : "") + shown)
        shift.typedLetter()
        clearTransient()
        swipe = SwipeRecord(word: shown, candidates: words, chosen: 0, mode: mode)
        wordIsSwiped = true
        wordIsItem = false
        lastWasSpace = false
        afterEdit()
    }

    private func alternativeIndices(of record: SwipeRecord) -> [Int] {
        Array(record.candidates.indices.filter { $0 != record.chosen }.prefix(3))
    }

    private func swapSwipedWord(toAlternative index: Int) {
        guard var record = swipe else { return }
        let indices = alternativeIndices(of: record)
        guard indices.indices.contains(index) else { return }
        let newIndex = indices[index]
        let newWord = ShiftModel.cased(record.candidates[newIndex], mode: record.mode)
        ensureTail()
        tracker.noteEdit(at: now())
        for _ in record.word { proxy.deleteBackward() }
        proxy.insertText(newWord)
        _ = planner.deletedWord(record.word)
        onSpeak?(planner.insertedWord(newWord))
        removeFromTail(record.word.count)
        append(newWord)
        record.word = newWord
        record.chosen = newIndex
        swipe = record
        afterEdit()
    }

    // MARK: Cursor moves

    private func snapshotNow() -> ContextSnapshot {
        ContextSnapshot(before: proxy.documentContextBeforeInput, after: proxy.documentContextAfterInput)
    }

    /// True while a move has been sent but iOS hasn't shown the new text around the cursor yet.
    private func contextIsStale() -> Bool {
        guard let last = lastMoveSnapshot, now() - lastMoveTime < Self.moveWait else { return false }
        return snapshotNow() == last
    }

    private func requestMove(_ request: PendingMove) {
        guard contextIsStale() else {
            performMove(request)
            return
        }
        // Wait for the new context, or a short timeout. A held arrow adds no extra moves.
        switch (request, deferredMove) {
        case (.slide(let steps), .slide(let waiting)?): deferredMove = .slide(steps + waiting)
        case (_, nil): deferredMove = request
        default: break
        }
        moveTimer.once(after: Self.moveWait) { [weak self] in self?.flushDeferredMove() }
    }

    private func flushDeferredMove() {
        moveTimer.cancel()
        guard let request = deferredMove else { return }
        deferredMove = nil
        performMove(request)
    }

    private func performMove(_ request: PendingMove) {
        let proxy = self.proxy
        let before = proxy.documentContextBeforeInput
        let after = proxy.documentContextAfterInput
        let hasContext = before != nil || after != nil
        var offset = 0
        var slideShortfall = false
        var utterance: Utterance?
        switch request {
        case .named(let move, _):
            let passed = CursorMovement.passedText(for: move, before: before ?? "", after: after ?? "")
            offset = CursorOffset.value(for: move, passed: passed, hasContext: hasContext)
            if hasContext {
                let line = CursorMovement.destinationLine(for: move, before: before ?? "", after: after ?? "")
                utterance = CursorSpeech.utterance(for: move, passed: passed, speech: settings.speech, line: line)
            }
        case .slide(let steps):
            let forward = steps > 0
            let count = abs(steps)
            let passed = forward ? String((after ?? "").prefix(count)) : String((before ?? "").suffix(count))
            offset = hasContext ? CursorOffset.slide(forward: forward, passed: passed) : steps
            slideShortfall = hasContext && passed.count < count
            if hasContext {
                utterance = CursorSpeech.slideUtterance(forward: forward, passed: passed, speech: settings.speech)
            }
        }
        lastMoveSnapshot = ContextSnapshot(before: before, after: after)
        lastMoveTime = now()
        var reachedEdge = false
        switch request {
        case .named(_, let repeating):
            if offset != 0 || !repeating { moveEdgeReported = false }
            if repeating, hasContext, offset == 0, !moveEdgeReported {
                moveEdgeReported = true
                reachedEdge = true
            }
        case .slide:
            if slideShortfall {
                if !slideEdgeReported { reachedEdge = true }
                slideEdgeReported = true
            } else {
                slideEdgeReported = false
            }
        }
        if offset != 0 {
            tracker.noteEdit(at: now())
            proxy.adjustTextPosition(byCharacterOffset: offset)
        }
        forgetPosition()
        if let utterance { onSpeak?([utterance]) }
        afterEdit()
        if reachedEdge { onEdge?() }
    }

    // MARK: State

    private func clearTransient() {
        swipe = nil
        correction = nil
        accepted = nil
    }

    private func forgetPosition() {
        planner.reset()
        clearTransient()
        rejected = []
        wordIsSwiped = false
        wordIsItem = false
        wordIsName = false
        tail = nil
        deleteView = nil
        stuck = nil
        lastWasSpace = false
    }

    private func ensureTail() {
        if tail == nil {
            tail = String((proxy.documentContextBeforeInput ?? "").suffix(Self.tailLength))
        }
    }

    private func append(_ text: String) {
        tail = String(((tail ?? "") + text).suffix(Self.tailLength))
    }

    private func removeFromTail(_ count: Int) {
        guard var current = tail else { return }
        current.removeLast(min(count, current.count))
        tail = current.isEmpty ? nil : current
    }

    private func afterEdit() {
        refreshAutoCapitals()
        updateSuggestions()
        onChange?()
    }

    private func refreshAutoCapitals() {
        guard settings.typing.automaticCapitals else {
            shift.clearAutomatic()
            return
        }
        let before = tail ?? proxy.documentContextBeforeInput ?? ""
        shift.applyAutomatic(AutoCapitals.wantsCapital(rule: CapitalsRule(proxy.autocapitalizationType),
                                                       before: before))
    }
}
