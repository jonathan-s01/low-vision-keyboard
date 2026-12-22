import CoreGraphics
import KeyboardCore
import XCTest

final class LogicTests: XCTestCase {
    func testShiftDoubleTapLocks() {
        var shift = ShiftModel()
        shift.tap(at: 1)
        XCTAssertEqual(shift.mode, .on)
        shift.tap(at: 1.2)
        XCTAssertEqual(shift.mode, .locked)
        shift.tap(at: 5)
        XCTAssertEqual(shift.mode, .off)
    }

    func testShiftSingleTapToggles() {
        var shift = ShiftModel()
        shift.tap(at: 1)
        shift.tap(at: 3)
        XCTAssertEqual(shift.mode, .off)
    }

    func testLetterClearsOneShotShiftOnly() {
        var shift = ShiftModel()
        shift.tap(at: 0)
        shift.typedLetter()
        XCTAssertEqual(shift.mode, .off)
        shift.tap(at: 10)
        shift.tap(at: 10.1)
        shift.typedLetter()
        XCTAssertEqual(shift.mode, .locked)
    }

    func testAutomaticShiftNeverOverridesPress() {
        var shift = ShiftModel()
        shift.applyAutomatic(true)
        XCTAssertEqual(shift.mode, .on)
        shift.applyAutomatic(false)
        XCTAssertEqual(shift.mode, .off)
        shift.tap(at: 0)
        shift.applyAutomatic(false)
        XCTAssertEqual(shift.mode, .on)
    }

    func testCasing() {
        XCTAssertEqual(ShiftModel.cased("hello", mode: .on), "Hello")
        XCTAssertEqual(ShiftModel.cased("hello", mode: .locked), "HELLO")
        XCTAssertEqual(ShiftModel.cased("I'm", mode: .off), "I'm")
    }

    func testSentenceCapitals() {
        func wants(_ text: String) -> Bool { AutoCapitals.wantsCapital(rule: .sentences, before: text) }
        XCTAssertTrue(wants(""))
        XCTAssertTrue(wants("Hi. "))
        XCTAssertTrue(wants("Hi\n"))
        XCTAssertFalse(wants("Hi "))
        XCTAssertFalse(wants("Hi."))
        XCTAssertFalse(wants("Hi"))
        XCTAssertTrue(AutoCapitals.wantsCapital(rule: .words, before: "a "))
        XCTAssertFalse(AutoCapitals.wantsCapital(rule: .none, before: ""))
    }

    func testDoubleSpace() {
        XCTAssertTrue(DoubleSpace.shouldReplace(before: "hello ", lastWasSpace: true, elapsed: 0.5))
        XCTAssertFalse(DoubleSpace.shouldReplace(before: "hello ", lastWasSpace: true, elapsed: 5))
        XCTAssertFalse(DoubleSpace.shouldReplace(before: "hello. ", lastWasSpace: true, elapsed: 0.5))
        XCTAssertFalse(DoubleSpace.shouldReplace(before: "hello ", lastWasSpace: false, elapsed: 0.5))
    }

    func testPageAfterSpace() {
        XCTAssertEqual(PageRules.pageAfterSpace(current: .symbolic, lastTyped: ")"), .letters)
        XCTAssertNil(PageRules.pageAfterSpace(current: .symbolic, lastTyped: "7"))
        XCTAssertNil(PageRules.pageAfterSpace(current: .letters, lastTyped: ")"))
    }

    func testLeadingSpace() {
        XCTAssertTrue(SwipeInsertion.needsLeadingSpace(before: "hello", lastTyped: nil))
        XCTAssertFalse(SwipeInsertion.needsLeadingSpace(before: "hello ", lastTyped: nil))
        XCTAssertFalse(SwipeInsertion.needsLeadingSpace(before: "", lastTyped: nil))
        XCTAssertFalse(SwipeInsertion.needsLeadingSpace(before: "(", lastTyped: nil))
        XCTAssertTrue(SwipeInsertion.needsLeadingSpace(before: nil, lastTyped: "."))
        XCTAssertFalse(SwipeInsertion.needsLeadingSpace(before: nil, lastTyped: nil))
    }

    func testAccents() {
        XCTAssertTrue(Accents.choices(for: "e").contains("é"))
        XCTAssertTrue(Accents.choices(for: "E").contains("É"))
        XCTAssertTrue(Accents.choices(for: "q").isEmpty)
        XCTAssertTrue(Accents.choices(for: "S").allSatisfy { $0.count == 1 })
    }

    func testOrderedQueueWaitsForReservedSlot() {
        var queue = OrderedQueue<String>()
        queue.append("a")
        let slot = queue.reserve()
        queue.append("c")
        XCTAssertEqual(queue.takeReady(), ["a"])
        queue.fill(slot, with: "b")
        XCTAssertEqual(queue.takeReady(), ["b", "c"])
        XCTAssertTrue(queue.isEmpty)
    }

    func testOwnEdits() {
        var tracker = OwnEditTracker()
        XCTAssertFalse(tracker.isOwn(at: 1))
        tracker.noteEdit(at: 1)
        XCTAssertTrue(tracker.isOwn(at: 1.1))
        XCTAssertFalse(tracker.isOwn(at: 2))
    }

    func testHeight() {
        XCTAssertEqual(KeyboardSizing.height(screen: CGSize(width: 393, height: 852), fraction: 0.4, isPad: false), 340.8, accuracy: 0.1)
        XCTAssertEqual(KeyboardSizing.height(screen: CGSize(width: 852, height: 393), fraction: 0.25, isPad: false), 160)
        XCTAssertLessThanOrEqual(KeyboardSizing.height(screen: CGSize(width: 1024, height: 1366), fraction: 0.5, isPad: true), 520)
    }

    func testPolicyHoldsComeAfterRest() {
        var typing = TypingSettings()
        typing.restDelay = 0.6
        typing.deleteRepeatDelay = 0.3
        let policy = TouchPolicy(typing)
        XCTAssertGreaterThan(policy.deleteHoldDelay, policy.restDelay)
        XCTAssertGreaterThan(policy.accentDelay, policy.restDelay)
        XCTAssertGreaterThan(policy.cursorDelay, policy.restDelay)
    }

    func testFastDeleteComesAfterRepeatingStarts() {
        var typing = TypingSettings()
        typing.restDelay = 0.35
        typing.deleteRepeatDelay = 0.5
        typing.deleteFastDelay = 2
        var policy = TouchPolicy(typing)
        XCTAssertEqual(policy.deleteRepeatStart, 0.5, accuracy: 0.001)
        XCTAssertEqual(policy.deleteWordsAfterRepeatStart, 1.5, accuracy: 0.001)
        // Never sooner than half a second of letters, however the thresholds are set.
        typing.deleteFastDelay = 0.2
        policy = TouchPolicy(typing)
        XCTAssertEqual(policy.deleteWordsAfterRepeatStart, 0.5, accuracy: 0.001)
        // Typing on touch repeats from the repeat delay itself.
        typing.typesOnTouch = true
        typing.deleteRepeatDelay = 0.3
        typing.deleteFastDelay = 1
        policy = TouchPolicy(typing)
        XCTAssertEqual(policy.deleteRepeatStart, 0.3, accuracy: 0.001)
        XCTAssertEqual(policy.deleteWordsAfterRepeatStart, 0.7, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(policy.deleteWordInterval, 0.3)
    }

    func testSearchQueryWordDelete() {
        var query = SearchQuery()
        "red car ".forEach { query.type(String($0)) }
        query.deleteWord()
        XCTAssertEqual(query.text, "red ")
        query.deleteWord()
        XCTAssertEqual(query.text, "")
        query.deleteWord()
        XCTAssertEqual(query.text, "")
    }

    func testMovedFar() {
        XCTAssertTrue(TouchRules.movedFar(from: .zero, to: CGPoint(x: 21, y: 0), keyWidth: 40))
        XCTAssertFalse(TouchRules.movedFar(from: .zero, to: CGPoint(x: 15, y: 0), keyWidth: 40))
    }

    func testSpeechParameters() {
        XCTAssertEqual(SpeechParameters.pitch(Utterance("x", pitch: .low)), 0.7)
        XCTAssertEqual(SpeechParameters.pitch(Utterance("x")), 1)
        XCTAssertFalse(SpeechParameters.isAllowed(SpeechSettings(), voiceOverRunning: true))
        XCTAssertTrue(SpeechParameters.isAllowed(SpeechSettings(), voiceOverRunning: false))
        // With direct touch VoiceOver stays quiet on the keys, so the keyboard speaks.
        XCTAssertTrue(SpeechParameters.isAllowed(SpeechSettings(), voiceOverRunning: true, directTouch: true))
    }

    func testChoiceFramesStayInside() {
        let size = CGSize(width: 390, height: 200)
        for count in 2...9 {
            let frames = ChoiceLayout.frames(count: count, in: size)
            XCTAssertEqual(frames.count, count)
            for frame in frames { XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame)) }
        }
    }

    func testEmojiFavouritesFirst() {
        let thumbs = EmojiItem(text: "👍", name: "thumbs up", skinTones: ["👍🏻"])
        let sections = EmojiRules.sections(favourites: ["👍", "🤷‍♂️"],
                                           categories: [EmojiSection(title: "Hands", icon: "👍", items: [thumbs])])
        XCTAssertEqual(sections.map(\.title), ["Favourites", "Hands"])
        XCTAssertEqual(sections[0].items[0].name, "thumbs up")
        XCTAssertTrue(sections[0].items[0].takesSkinTone)
        XCTAssertEqual(EmojiRules.sections(favourites: [], categories: []).count, 0)
    }

    func testSpaceBeforeTypedAfterSwipe() {
        XCTAssertTrue(SwipeInsertion.needsSpaceBeforeTyped("a", afterSwipe: true))
        XCTAssertTrue(SwipeInsertion.needsSpaceBeforeTyped("7", afterSwipe: true))
        XCTAssertFalse(SwipeInsertion.needsSpaceBeforeTyped(".", afterSwipe: true))
        XCTAssertFalse(SwipeInsertion.needsSpaceBeforeTyped(",", afterSwipe: true))
        XCTAssertFalse(SwipeInsertion.needsSpaceBeforeTyped("a", afterSwipe: false))
    }

    func testManualShift() {
        var shift = ShiftModel()
        shift.applyAutomatic(true)
        XCTAssertFalse(shift.isManual)
        shift.typedLetter()
        shift.tap(at: 0)
        XCTAssertTrue(shift.isManual)
    }

    private let fixes = ["teh": "the", "dont": "don't", "recieve": "receive"]

    private func correct(_ word: String, restored: Set<String> = [], lexicon: LexiconIndex = LexiconIndex(),
                         isName: Bool = false) -> String? {
        AutocorrectRules.correction(for: word, restored: restored, lexicon: lexicon, isName: isName) { fixes[$0] }
    }

    func testAutocorrectKeepsCase() {
        XCTAssertEqual(correct("teh"), "the")
        XCTAssertEqual(correct("Teh"), "The")
        XCTAssertNil(correct("TEH"))
        XCTAssertEqual(AutocorrectRules.matchCase(typed: "TEH", corrected: "the"), "THE")
        XCTAssertNil(correct("the"))
    }

    func testAutocorrectSkips() {
        XCTAssertNil(correct("teh", restored: ["teh"]))
        XCTAssertNil(correct("t3h"))
        XCTAssertNil(correct("NASA"))
        XCTAssertNil(correct("teh", lexicon: LexiconIndex(entries: ["teh": "teh"])))
    }

    func testLexiconReplacementWins() {
        XCTAssertEqual(correct("omw", lexicon: LexiconIndex(entries: ["omw": "On my way!"])), "On my way!")
    }

    func testNamesOnlyGainApostrophe() {
        XCTAssertNil(correct("Teh", isName: true))
        XCTAssertEqual(correct("Dont", isName: true), "Don't")
        XCTAssertEqual(correct("Dont"), "Don't")
    }

    func testTriggersAndFields() {
        for text in [" ", "\n", ".", ",", "?", "!", ";", ":"] { XCTAssertTrue(AutocorrectRules.isTrigger(text)) }
        XCTAssertFalse(AutocorrectRules.isTrigger("a"))
        XCTAssertFalse(AutocorrectRules.isTrigger("-"))
        XCTAssertTrue(AutocorrectRules.allowsField(autocorrectionOff: false, keyboardBlocks: false, isSecure: false))
        XCTAssertFalse(AutocorrectRules.allowsField(autocorrectionOff: true, keyboardBlocks: false, isSecure: false))
        XCTAssertFalse(AutocorrectRules.allowsField(autocorrectionOff: false, keyboardBlocks: true, isSecure: false))
    }

    func testNeighbors() {
        func frame(_ x: Double, _ row: Double) -> CGRect { CGRect(x: x * 40, y: row * 50, width: 40, height: 50) }
        let map = NeighborMap.make(frames: ["q": frame(0, 0), "w": frame(1, 0), "e": frame(2, 0), "a": frame(0.5, 1)])
        XCTAssertTrue(map["q"]?.contains("w") == true)
        XCTAssertTrue(map["q"]?.contains("a") == true)
        XCTAssertTrue(map["w"]?.contains("a") == true)
        XCTAssertFalse(map["q"]?.contains("e") == true)
    }

    func testEmojiSearchMatching() {
        XCTAssertTrue(EmojiRules.matches(query: "thu", name: "thumbs up"))
        XCTAssertTrue(EmojiRules.matches(query: "up thu", name: "thumbs up"))
        XCTAssertFalse(EmojiRules.matches(query: "umb", name: "thumbs up"))
        XCTAssertFalse(EmojiRules.matches(query: "thu dow", name: "thumbs up"))
        XCTAssertFalse(EmojiRules.matches(query: "  ", name: "thumbs up"))
        XCTAssertTrue(EmojiRules.matches(query: "face tea", name: "face with tears of joy"))
    }

    func testEmojiSearchResults() {
        let a = EmojiItem(text: "👍", name: "thumbs up")
        let b = EmojiItem(text: "👎", name: "thumbs down")
        let sections = [EmojiSection(title: "A", icon: "👍", items: [a, b]),
                        EmojiSection(title: "B", icon: "👍", items: [a])]
        XCTAssertEqual(EmojiRules.results(query: "thumbs", in: sections), [a, b])
        XCTAssertEqual(EmojiRules.results(query: "down", in: sections), [b])
        XCTAssertTrue(EmojiRules.results(query: "", in: sections).isEmpty)
    }

    func testSearchQuery() {
        var query = SearchQuery()
        query.space()
        XCTAssertEqual(query.text, "")
        query.type("a")
        query.space()
        query.space()
        query.type("b")
        XCTAssertEqual(query.text, "a b")
        query.deleteBackward()
        XCTAssertEqual(query.text, "a ")
    }

    func testCursorOffsets() {
        XCTAssertEqual(CursorOffset.value(for: .characterBack, passed: "a", hasContext: true), -1)
        XCTAssertEqual(CursorOffset.value(for: .wordForward, passed: " hello", hasContext: true), 6)
        XCTAssertEqual(CursorOffset.value(for: .characterForward, passed: "", hasContext: true), 0)
        XCTAssertEqual(CursorOffset.value(for: .characterForward, passed: "", hasContext: false), 1)
        XCTAssertEqual(CursorOffset.value(for: .characterBack, passed: "", hasContext: false), -1)
        XCTAssertEqual(CursorOffset.value(for: .wordBack, passed: "", hasContext: false), 0)
        XCTAssertEqual(CursorOffset.value(for: .characterBack, passed: "😀", hasContext: true), -2)
    }

    func testCursorSpeechFollowsSettings() {
        var speech = SpeechSettings()
        speech.speaksWords = false
        XCTAssertNotNil(CursorSpeech.utterance(for: .characterForward, passed: "a", speech: speech))
        XCTAssertNil(CursorSpeech.utterance(for: .wordForward, passed: " hello", speech: speech))
        speech.speaksCharacters = false
        speech.speaksWords = true
        XCTAssertNil(CursorSpeech.utterance(for: .characterForward, passed: "a", speech: speech))
        XCTAssertEqual(CursorSpeech.utterance(for: .wordForward, passed: " hello", speech: speech)?.text, "hello")
        XCTAssertEqual(CursorSpeech.utterance(for: .characterBack, passed: "", speech: speech)?.text, "start")
        speech.speaksWords = false
        XCTAssertNil(CursorSpeech.utterance(for: .characterBack, passed: "", speech: speech))
        XCTAssertNil(CursorSpeech.slideUtterance(forward: true, passed: "a", speech: speech))
        XCTAssertEqual(CursorSpeech.slideUtterance(forward: true, passed: "ab", speech: SpeechSettings())?.text, "b")
        XCTAssertEqual(CursorSpeech.slideUtterance(forward: false, passed: "ab", speech: SpeechSettings())?.text, "a")
    }

    func testLineMovesUseTheTraversedTextAndSayTheLine() {
        let speech = SpeechSettings()
        let passed = CursorMovement.passedText(for: .lineUp, before: "ab\ncd", after: "")
        XCTAssertEqual(CursorOffset.value(for: .lineUp, passed: passed, hasContext: true), -3)
        let down = CursorMovement.passedText(for: .lineDown, before: "ab", after: "c\nxyz")
        XCTAssertEqual(CursorOffset.value(for: .lineDown, passed: down, hasContext: true), 4)
        let line = CursorMovement.destinationLine(for: .lineUp, before: "ab\ncd", after: "")
        XCTAssertEqual(CursorSpeech.utterance(for: .lineUp, passed: passed, speech: speech, line: line)?.text, "ab")
        XCTAssertEqual(CursorSpeech.utterance(for: .lineUp, passed: "", speech: speech, line: nil)?.text, "start")
        XCTAssertEqual(CursorSpeech.utterance(for: .lineDown, passed: "x", speech: speech, line: "  ")?.text, "blank line")
        // Without any context iOS gave, up and down do nothing.
        XCTAssertEqual(CursorOffset.value(for: .lineUp, passed: "", hasContext: false), 0)
        XCTAssertEqual(CursorOffset.value(for: .lineDown, passed: "", hasContext: false), 0)
    }

    func testPageDeleteKeyMatchesTheLettersPage() {
        let size = CGSize(width: 430, height: 300)
        for (layout, number, gap, spacing) in [(KeyboardLayout.letters, false, 0.0, 4.0), (.letters, true, 10, 4),
                                               (.letters, true, 0, 8), (.wideLetters, false, 0, 4)] {
            let geometry = KeyboardGeometry(layout: layout, size: size, spacing: spacing, showsNumberRow: number,
                                            hidden: ["nextKeyboard"], numberRowGap: gap)
            let letters = geometry.keys.first { $0.key.action == .backspace }!.frame
            let page = PageDeleteKey.frame(layout: layout, size: size, spacing: spacing, showsNumberRow: number,
                                           numberRowGap: gap)
            XCTAssertEqual(page, letters)
            let beside = PageDeleteKey.widthBesideDelete(page, pageWidth: size.width)
            XCTAssertLessThan(beside, letters.minX)
            XCTAssertGreaterThan(beside, size.width / 2)
        }
        XCTAssertNil(PageDeleteKey.frame(layout: .letters, size: .zero, spacing: 4, showsNumberRow: false, numberRowGap: 0))
        XCTAssertEqual(PageDeleteKey.widthBesideDelete(nil, pageWidth: 400), 400)
    }

    func testPageKeyFramesComeFromTheLettersPageForEveryPage() {
        let size = CGSize(width: 430, height: 300)
        for (letters, number, gap, spacing) in [(KeyboardLayout.letters, false, 0.0, 4.0), (.letters, true, 10, 4),
                                                (.wideLetters, false, 0, 4), (.wideLetters, true, 10, 8)] {
            let frames = PageKeyFrames.make(letters: letters, size: size, spacing: spacing, showsNumberRow: number,
                                            numberRowGap: gap)!
            let lettersGeometry = KeyboardGeometry(layout: letters, size: size, spacing: spacing,
                                                   showsNumberRow: number, numberRowGap: gap)
            func frame(_ geometry: KeyboardGeometry, _ id: String) -> CGRect { geometry.keys.first { $0.key.id == id }!.frame }
            XCTAssertEqual(frames.delete, frame(lettersGeometry, "backspace"))
            XCTAssertEqual(frames.back, frame(lettersGeometry, "page.numbers"))
            XCTAssertEqual(frames.nextKeyboard, frame(lettersGeometry, "nextKeyboard"))
            XCTAssertEqual(frames.bottomRow.maxY, size.height)
            XCTAssertEqual(frames.bottomRow.minY, frame(lettersGeometry, "space").minY, accuracy: 0.001)
            // The numbers and symbols pages put ABC and delete in the very same places.
            for page in [KeyboardLayout.numbers, .symbols] {
                let geometry = KeyboardGeometry.page(page, letters: letters, size: size, spacing: spacing,
                                                     showsNumberRow: number, numberRowGap: gap)
                XCTAssertEqual(frame(geometry, "backspace"), frames.delete)
                XCTAssertEqual(frame(geometry, "page.letters"), frames.back)
            }
            // The page content stops above the bottom row and left of delete.
            XCTAssertLessThan(frames.bottomRow.minY, frames.bottomRow.maxY)
            XCTAssertLessThan(frames.delete.maxY, frames.bottomRow.minY + 0.001)
        }
        XCTAssertNil(PageKeyFrames.make(letters: .letters, size: .zero, spacing: 4, showsNumberRow: false, numberRowGap: 0))
    }

    /// Phone, small phone, landscape phone and iPad pages, with and without the strip's extra room.
    private let toolsCases: [(page: CGSize, letters: CGSize)] = [
        (CGSize(width: 430, height: 341), CGSize(width: 430, height: 287)),
        (CGSize(width: 375, height: 260), CGSize(width: 375, height: 216)),
        (CGSize(width: 852, height: 200), CGSize(width: 852, height: 160)),
        (CGSize(width: 1024, height: 360), CGSize(width: 1024, height: 300)),
        (CGSize(width: 820, height: 480), CGSize(width: 820, height: 480)),
    ]

    func testToolsPageKeepsEverythingInsideTheRoomAndClearOfDeleteAtEverySize() {
        for (page, letters) in toolsCases {
            for showsGlobe in [false, true] {
                let frames = PageKeyFrames.make(letters: .letters, size: letters, spacing: 4, showsNumberRow: false,
                                                numberRowGap: 0, pageHeight: page.height)!
                let layout = ToolsPageLayout.make(page: page, frames: frames, showsNextKeyboard: showsGlobe)
                let room = CGRect(origin: .zero, size: page)
                XCTAssertEqual(layout.pad.count, 6)
                XCTAssertEqual(layout.utility.count, 3)
                XCTAssertEqual(layout.speak.count, 2)
                XCTAssertEqual(layout.bottom.count, 3)
                for frame in layout.pad + layout.utility + layout.speak + layout.bottom {
                    XCTAssertGreaterThan(frame.width, 10, "\(page)")
                    XCTAssertGreaterThan(frame.height, 10, "\(page)")
                    XCTAssertTrue(room.contains(frame), "\(frame) outside \(room)")
                    // Nothing covers delete, ABC or the globe.
                    for key in [frames.delete, frames.back] + (showsGlobe ? [frames.nextKeyboard].compactMap { $0 } : []) {
                        XCTAssertFalse(frame.intersects(key), "\(frame) over \(key) at \(page)")
                    }
                }
                // The pad fits the visible room whole whenever the layout doesn't scroll.
                if layout.contentHeight <= layout.visible.height + 0.5 {
                    for frame in layout.pad + layout.utility { XCTAssertTrue(layout.visible.contains(frame)) }
                } else {
                    for frame in layout.pad { XCTAssertTrue(layout.visible.contains(frame), "pad is cut off at \(page)") }
                }
                // Six equal pad keys, in two rows of three.
                XCTAssertEqual(Set(layout.pad.map(\.size)).count, 1)
                XCTAssertEqual(Set(layout.pad.map(\.minY)).count, 2)
                XCTAssertEqual(layout.pad[0].minX, layout.pad[3].minX)
                XCTAssertEqual(layout.pad[1].minX, layout.pad[4].minX)
                XCTAssertLessThan(layout.pad[0].maxX, layout.pad[1].minX)
                XCTAssertLessThan(layout.pad[1].maxX, layout.pad[2].minX)
                XCTAssertLessThanOrEqual(layout.pad[0].height, ToolsPageLayout.maxKeyHeight)
                // The speak buttons are in the column above delete, the bottom ones to the right of ABC.
                for frame in layout.speak {
                    XCTAssertEqual(frame.minX, frames.delete.minX)
                    XCTAssertLessThanOrEqual(frame.maxY, frames.delete.minY)
                }
                XCTAssertGreaterThanOrEqual(layout.bottom[0].minX, frames.back.maxX)
                XCTAssertEqual(layout.bottom[0].minY, frames.back.minY)
                XCTAssertEqual(layout.bottom[0].height, frames.back.height)
            }
        }
        XCTAssertEqual(ToolsPageLayout.make(page: .zero, frames: nil, showsNextKeyboard: false), ToolsPageLayout())
    }

    func testToolsPageKeysAreComfortableUnlessItScrolls() {
        for (page, letters) in toolsCases {
            let frames = PageKeyFrames.make(letters: .letters, size: letters, spacing: 4, showsNumberRow: false,
                                            numberRowGap: 0, pageHeight: page.height)!
            let layout = ToolsPageLayout.make(page: page, frames: frames, showsNextKeyboard: false)
            if layout.contentHeight <= layout.visible.height + 0.5 {
                XCTAssertGreaterThanOrEqual(layout.pad[0].height, ToolsPageLayout.comfortableKeyHeight)
                XCTAssertGreaterThanOrEqual(layout.utility[0].height, ToolsPageLayout.comfortableKeyHeight)
            } else {
                XCTAssertGreaterThanOrEqual(layout.utility[0].height, ToolsPageLayout.comfortableKeyHeight)
            }
        }
        // A normal phone needs no scrolling at all.
        let frames = PageKeyFrames.make(letters: .letters, size: CGSize(width: 430, height: 287), spacing: 4,
                                        showsNumberRow: false, numberRowGap: 0, pageHeight: 341)!
        let layout = ToolsPageLayout.make(page: CGSize(width: 430, height: 341), frames: frames, showsNextKeyboard: true)
        XCTAssertEqual(layout.contentHeight, layout.visible.height, accuracy: 0.5)
        XCTAssertGreaterThan(ToolsPageLayout.symbolSize(in: layout.pad[0], labelScale: 1), 20)
        for scale in [0.2, 1, 1.5, 3] {
            for frame in layout.pad {
                XCTAssertLessThanOrEqual(ToolsPageLayout.symbolSize(in: frame, labelScale: scale),
                                         min(frame.width, frame.height) * 0.75 + 0.001)
            }
        }
    }

    func testThemeColumnsAlwaysAtLeastOne() {
        XCTAssertEqual(ToolsPageLayout.themeColumns(width: 0), 1)
        XCTAssertEqual(ToolsPageLayout.themeColumns(width: 300), 1)
        XCTAssertGreaterThan(ToolsPageLayout.themeColumns(width: 900), 3)
    }

    func testPageKeyFramesStayAtTheSameDistanceFromTheBottomWhenThePageGrows() {
        let letters = CGSize(width: 430, height: 287)
        let plain = PageKeyFrames.make(letters: .letters, size: letters, spacing: 4, showsNumberRow: false, numberRowGap: 0)!
        for extra in [54.0, 200.0] {
            let tall = PageKeyFrames.make(letters: .letters, size: letters, spacing: 4, showsNumberRow: false,
                                          numberRowGap: 0, pageHeight: letters.height + extra)!
            XCTAssertEqual(tall.delete, plain.delete.offsetBy(dx: 0, dy: extra))
            XCTAssertEqual(tall.back, plain.back.offsetBy(dx: 0, dy: extra))
            XCTAssertEqual(tall.returnKey, plain.returnKey.offsetBy(dx: 0, dy: extra))
            XCTAssertEqual(tall.bottomRow.maxY, letters.height + extra)
            XCTAssertEqual(tall.bottomRow.height, plain.bottomRow.height, accuracy: 0.001)
            XCTAssertEqual(tall.all["q"], plain.all["q"]!.offsetBy(dx: 0, dy: extra))
        }
    }

    func testHoldingTheNumbersKeyOpensSavedTextAfterItsOwnDelay() {
        XCTAssertEqual(TypingSettings().savedTextHoldDelay, 0.4)
        XCTAssertEqual(TouchPolicy(TypingSettings()).savedTextHoldDelay, 0.4)
        var typing = TypingSettings()
        typing.savedTextHoldDelay = 0.9
        XCTAssertEqual(TouchPolicy(typing).savedTextHoldDelay, 0.9)
        typing.savedTextHoldDelay = 0
        XCTAssertEqual(TouchPolicy(typing).savedTextHoldDelay, 0.2)
        // It is a different, longer hold than More's, so the two never fight.
        XCTAssertGreaterThan(TouchPolicy(TypingSettings()).savedTextHoldDelay, TouchPolicy(TypingSettings()).speakLastWordDelay)
    }

    func testTheTapCorrectionReachesTheTouchPolicyClamped() {
        XCTAssertTrue(TouchPolicy(TypingSettings()).tapCorrection.isZero)
        var typing = TypingSettings()
        typing.tapCorrection = TapCorrection(x: [9, 0, -9], y: [0.2, 0, 0, 0])
        let policy = TouchPolicy(typing)
        XCTAssertEqual(policy.tapCorrection.x, [0.4, 0, -0.4])
        // The same key is found whichever way the keyboard asks: the policy's correction is what
        // TouchController hands to the geometry for taps, the pressed key, the bubble and VoiceOver.
        let geometry = KeyboardGeometry(layout: .letters, size: CGSize(width: 430, height: 320), spacing: 6)
        let q = geometry.keys.first { $0.key.id == "q" }!
        let landedLeftOfQ = CGPoint(x: 0.5, y: q.frame.midY)
        XCTAssertEqual(geometry.key(at: landedLeftOfQ, correctedBy: policy.tapCorrection)?.key.id, "q")
    }

    func testTheHoldIsOnTheLettersPageKeyOnly() {
        // The key held is the 123 key, which is the only key on the letters page with this action.
        let holdKeys = KeyboardLayout.letters.rows.flatMap { $0 }.filter { $0.action == .page(.numbers) }
        XCTAssertEqual(holdKeys.map(\.id), ["page.numbers"])
    }

    func testHoldingMoreBeatsTheRestDelay() {
        XCTAssertEqual(TouchRules.speakLastWordDelay, 0.25)
        XCTAssertEqual(TouchPolicy(TypingSettings()).speakLastWordDelay, TouchRules.speakLastWordDelay)
        XCTAssertLessThan(TouchRules.speakLastWordDelay, TouchPolicy(TypingSettings()).restDelay)
        var typing = TypingSettings()
        typing.speakLastWordDelay = 0.8
        XCTAssertEqual(TouchPolicy(typing).speakLastWordDelay, 0.8)
        typing.speakLastWordDelay = 0
        XCTAssertEqual(TouchPolicy(typing).speakLastWordDelay, 0.1)
    }

    func testPopupStaysInside() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 250)
        let middle = PopupRules.frame(for: CGRect(x: 100, y: 120, width: 36, height: 50), in: bounds)
        XCTAssertTrue(bounds.contains(middle))
        XCTAssertLessThan(middle.maxY, 120)
        let top = CGRect(x: 2, y: 0, width: 36, height: 50)
        let beside = PopupRules.frame(for: top, in: bounds)
        XCTAssertTrue(bounds.contains(beside))
        XCTAssertFalse(beside.intersects(top))
        let right = PopupRules.frame(for: CGRect(x: 350, y: 0, width: 36, height: 50), in: bounds)
        XCTAssertTrue(bounds.contains(right))
        XCTAssertFalse(right.intersects(CGRect(x: 350, y: 0, width: 36, height: 50)))
    }

    func testPopupAboveKeyAndEdgeKeys() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 300)
        for x in [2.0, 352.0] {
            let key = CGRect(x: x, y: 180, width: 36, height: 50)
            let frame = PopupRules.frame(for: key, in: bounds)
            XCTAssertTrue(bounds.contains(frame), "edge key at \(x)")
            XCTAssertLessThanOrEqual(frame.maxY, key.minY, "bubble sits above the edge key")
            XCTAssertFalse(frame.intersects(key))
        }
    }

    func testPopupGoesAboveTopRowOverTheStrip() {
        // A 340 point keyboard: a 54 point strip, then a number row key. The bubble draws over the strip.
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 340)
        for (x, size) in [(100.0, KeyPopupSize.small), (100, .medium), (100, .large), (2, .medium), (352, .large)] {
            let key = CGRect(x: x, y: 56, width: 36, height: 54)
            let frame = PopupRules.frame(for: key, in: bounds, size: size)
            XCTAssertTrue(bounds.contains(frame), "\(size) at \(x)")
            XCTAssertLessThanOrEqual(frame.maxY, key.minY, "above the key")
            XCTAssertFalse(frame.intersects(key))
            XCTAssertGreaterThanOrEqual(frame.minY, bounds.minY)
            XCTAssertGreaterThanOrEqual(frame.height, PopupRules.smallestAboveHeight)
        }
    }

    func testPopupUsesTheLargestSizeThatFitsAbove() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 400)
        let wide = CGRect(x: 100, y: 200, width: 36, height: 50)
        let large = PopupRules.frame(for: wide, in: bounds, size: .large)
        XCTAssertEqual(large.height, 110, accuracy: 0.01, "plenty of room keeps the chosen size")
        // Room for medium (80 high) but not large (110 high): medium is used.
        let tight = CGRect(x: 100, y: 90, width: 36, height: 50)
        let medium = PopupRules.frame(for: tight, in: bounds, size: .medium)
        let fitted = PopupRules.frame(for: tight, in: bounds, size: .large)
        XCTAssertEqual(fitted, medium)
        XCTAssertLessThan(fitted.height, large.height)
        XCTAssertLessThanOrEqual(fitted.maxY, tight.minY)
        // Room only for small: a large choice falls to small, and medium does too.
        let tighter = CGRect(x: 100, y: 76, width: 36, height: 50)
        XCTAssertEqual(PopupRules.frame(for: tighter, in: bounds, size: .large),
                       PopupRules.frame(for: tighter, in: bounds, size: .small))
        XCTAssertEqual(PopupRules.frame(for: tighter, in: bounds, size: .medium),
                       PopupRules.frame(for: tighter, in: bounds, size: .small))
        // A small choice never grows to a larger size.
        XCTAssertLessThanOrEqual(PopupRules.frame(for: wide, in: bounds, size: .small).height,
                                 PopupRules.frame(for: wide, in: bounds, size: .medium).height)
    }

    func testPopupFillsTheRoomAboveWhenNoSizeFits() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 300)
        let key = CGRect(x: 100, y: 60, width: 36, height: 50)
        let frame = PopupRules.frame(for: key, in: bounds)
        XCTAssertLessThanOrEqual(frame.maxY, key.minY)
        XCTAssertGreaterThanOrEqual(frame.minY, 0)
        XCTAssertGreaterThanOrEqual(frame.height, 50)
        XCTAssertEqual(frame.minY, 0, accuracy: 0.01, "uses all the room above")
    }

    func testPopupGoesBesideOnlyWithNoRoomAbove() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 300)
        let hidden = CGRect(x: 100, y: 30, width: 36, height: 50) // strip hidden: little room above
        let frame = PopupRules.frame(for: hidden, in: bounds)
        XCTAssertTrue(bounds.contains(frame))
        XCTAssertFalse(frame.intersects(hidden))
        XCTAssertGreaterThan(frame.minY, 0)
        XCTAssertGreaterThanOrEqual(frame.minX, hidden.maxX, "beside the key, on the side with more room")
        // Just enough room above keeps it above.
        let enough = CGRect(x: 100, y: PopupRules.smallestAboveHeight + 6, width: 36, height: 50)
        XCTAssertLessThanOrEqual(PopupRules.frame(for: enough, in: bounds).maxY, enough.minY)
        let short = CGRect(x: 100, y: PopupRules.smallestAboveHeight + 5, width: 36, height: 50)
        XCTAssertFalse(PopupRules.frame(for: short, in: bounds).minY <= 0 && PopupRules.frame(for: short, in: bounds).maxY <= short.minY)
    }

    func testPopupSizesGrow() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 400)
        let key = CGRect(x: 150, y: 300, width: 36, height: 50)
        let widths = KeyPopupSize.allCases.map { PopupRules.frame(for: key, in: bounds, size: $0).width }
        XCTAssertEqual(widths, widths.sorted())
        let small = PopupRules.frame(for: key, in: bounds, size: .medium, scale: 0.5)
        let big = PopupRules.frame(for: key, in: bounds, size: .medium, scale: 2)
        XCTAssertLessThan(small.width, big.width)
        XCTAssertTrue(bounds.contains(big))
    }

    func testHugePopupIsBigAndAwayFromTheFinger() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 300)
        let keys = [CGRect(x: 2, y: 100, width: 36, height: 50),
                    CGRect(x: 352, y: 100, width: 36, height: 50),
                    CGRect(x: 180, y: 200, width: 36, height: 50),
                    CGRect(x: 2, y: 2, width: 36, height: 50)]
        for key in keys {
            let frame = PopupRules.frame(for: key, in: bounds, size: .huge)
            XCTAssertTrue(bounds.contains(frame))
            XCTAssertGreaterThanOrEqual(frame.width, key.width * 2.9)
            XCTAssertGreaterThanOrEqual(frame.height, bounds.height * 0.7)
            XCTAssertFalse(frame.intersects(key.insetBy(dx: -key.width * 0.4, dy: 0)), "away from the finger")
        }
        // A left key puts it on the right and a right key puts it on the left.
        XCTAssertGreaterThan(PopupRules.frame(for: keys[0], in: bounds, size: .huge).minX, keys[0].maxX)
        XCTAssertLessThan(PopupRules.frame(for: keys[1], in: bounds, size: .huge).maxX, keys[1].minX)
    }

    /// What the swipe decoder receives must be the keys as drawn and touched.
    func testSwipeDecoderGetsTheDrawnKeys() {
        let sizes = [CGSize(width: 393, height: 216), CGSize(width: 430, height: 340),
                     CGSize(width: 852, height: 160), CGSize(width: 820, height: 260), CGSize(width: 1024, height: 330)]
        for arrangement in LetterArrangement.allCases {
            let layout = KeyboardLayout.layout(for: .letters, arrangement: arrangement)!
            for size in sizes {
                for numberRow in [false, true] {
                    for spacing in [0.0, 4.0, 12.0] {
                        for hidden in [Set<String>(), ["nextKeyboard"]] {
                            let geometry = KeyboardGeometry(layout: layout, size: size, spacing: spacing,
                                                            showsNumberRow: numberRow, hidden: hidden,
                                                            numberRowGap: numberRow ? 12 : 0)
                            let centers = geometry.letterCenters
                            let letters = geometry.keys.filter { TouchRules.isLetter($0.key) }
                            XCTAssertEqual(centers.count, letters.count)
                            for placed in letters {
                                guard case .character(let text) = placed.key.action, let letter = text.first else { continue }
                                XCTAssertEqual(centers[letter]?.x ?? -1, placed.frame.midX, accuracy: 0.0001)
                                XCTAssertEqual(centers[letter]?.y ?? -1, placed.frame.midY, accuracy: 0.0001)
                                // A touch on the centre of a key finds that key.
                                XCTAssertEqual(geometry.key(at: CGPoint(x: placed.frame.midX, y: placed.frame.midY))?.key.id,
                                               placed.key.id)
                            }
                            // The width the decoder gets is the drawn width of the first letter key.
                            XCTAssertEqual(geometry.letterKeyWidth, letters[0].frame.width, accuracy: 0.0001)
                            if arrangement == .qwerty {
                                // On QWERTY every letter key is the same width, so one width is right for all.
                                for placed in letters {
                                    XCTAssertEqual(placed.frame.width, geometry.letterKeyWidth, accuracy: 0.0001,
                                                   "\(placed.key.id) \(size) spacing \(spacing)")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func testSixRowsGetRoom() {
        let landscape = CGSize(width: 852, height: 393)
        XCTAssertGreaterThanOrEqual(KeyboardSizing.height(screen: landscape, fraction: 0.25, isPad: false, rows: 6), 224)
        XCTAssertEqual(KeyboardSizing.height(screen: landscape, fraction: 0.25, isPad: false, rows: 4), 160)
    }
}
