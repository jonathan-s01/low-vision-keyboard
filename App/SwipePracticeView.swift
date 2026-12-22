import KeyboardCore
import SwiftUI
import UIKit

/// One run of practice: which word is next, the swipes so far and the result.
@MainActor
@Observable
final class SwipePracticeSession {
    private(set) var swipes: [PracticeSwipe]
    private(set) var index = 0
    private(set) var message: String?
    private(set) var result: SwipePracticeResult?
    private(set) var analysing = false
    private(set) var failed = false
    /// False while only an earlier run's saved swipes are held.
    private(set) var startedFresh = false
    /// What each step did, so Redo last can take it back.
    private var history: [(index: Int, hadSwipe: Bool)] = []
    @ObservationIgnored private let store = SwipePracticeStore.standard()

    let words = SwipePractice.words

    init() {
        swipes = store?.load() ?? []
    }

    var word: String? { words.indices.contains(index) ? words[index] : nil }
    var canRedo: Bool { !history.isEmpty }
    var isFinished: Bool { index >= words.count }
    /// Saved swipes from an earlier run, when this one hasn't started.
    var hasSavedSwipes: Bool { !swipes.isEmpty }
    var progressText: String {
        guard let _ = word else { return "All \(words.count) words done" }
        return "Word \(index + 1) of \(words.count)"
    }

    func say(_ text: String?) { message = text }

    func record(_ capture: PracticeCapture) {
        guard let word else { return }
        beginFreshIfNeeded()
        swipes.append(PracticeSwipe(word: word, path: capture.points, times: capture.times,
                                    letterCenters: capture.letterCenters, keyPitch: capture.keyPitch))
        history.append((index, true))
        index += 1
        message = nil
    }

    func skip() {
        guard word != nil else { return }
        beginFreshIfNeeded()
        history.append((index, false))
        index += 1
        message = nil
    }

    func redoLast() {
        guard let last = history.popLast() else { return }
        if last.hadSwipe { swipes.removeLast() }
        index = last.index
        message = nil
    }

    func startAgain() {
        swipes = []
        history = []
        index = 0
        message = nil
        result = nil
        startedFresh = true
    }

    func closeResult() { result = nil }

    /// A new run starts from nothing. The swipes of an earlier run stay saved until this one is done.
    private func beginFreshIfNeeded() {
        if !startedFresh { swipes = []; startedFresh = true }
    }

    /// Saves the swipes and works out the result away from the main thread.
    func finish() async -> SwipePracticeResult? {
        analysing = true
        failed = false
        defer { analysing = false }
        let current = swipes
        let found = await Task.detached(priority: .userInitiated) { () -> SwipePracticeResult? in
            guard let decoder = try? TemplateSwipeDecoder.bundled() else { return nil }
            return SwipePractice.analyse(current, decoder: decoder)
        }.value
        // A run with too few swipes never replaces the saved one.
        if let store, found?.enoughSwipes == true { try? store.save(current) }
        failed = found == nil
        result = found
        return found
    }

    func deleteEverything() {
        store?.delete()
        startAgain()
    }
}

struct SwipePracticeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var session = SwipePracticeSession()
    @State private var confirmsDelete = false
    /// True when this run switched off a correction that was on before it.
    @State private var turnedOffEarlierCorrection = false
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize = 56.0

    var body: some View {
        Group {
            if session.analysing {
                ProgressView("Working out where you land")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if session.failed {
                Text("The word list could not be loaded, so there is no result. Nothing was changed.")
                    .padding()
            } else if let result = session.result {
                resultList(result)
            } else {
                practice
            }
        }
        .navigationTitle("Swipe practice")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Practice

    private var typing: TypingSettings { model.settings.typing }

    private var theme: Theme {
        let base = model.settings.theme(isDark: colorScheme == .dark)
        return UIAccessibility.isBoldTextEnabled ? base.boldened() : base
    }

    private var lettersLayout: KeyboardLayout { typing.layout(for: .letters) ?? .letters }

    private var practice: some View {
        GeometryReader { proxy in
            let screen = PracticeScreen.size(fallback: proxy.size)
            let rows = lettersLayout.rows.count + (typing.showsNumberRow ? 1 : 0)
            // The same rules as the keyboard: its height from the screen, the strip's room above the keys.
            let total = KeyboardSizing.height(screen: screen, fraction: typing.heightFraction,
                                              isPad: PracticeScreen.isPad, rows: rows,
                                              stripShown: typing.showsPreviewStrip)
            let strip = KeyboardSizing.stripHeight(total: total, shown: typing.showsPreviewStrip)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let word = session.word {
                            Text("Slide your finger through the letters of the word, then lift. Swipe on the keyboard below, as you would to type. Use one finger. Skip any word you can't do.")
                            Text(session.progressText).font(.headline)
                            Text(word)
                                .font(.system(size: wordSize, weight: .bold))
                                .minimumScaleFactor(0.5)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .accessibilityLabel("Word to swipe: \(word)")
                        } else {
                            Text("That was the last word. Choose Stop and see result.").font(.headline)
                        }
                        if let message = session.message {
                            Label(message, systemImage: "exclamationmark.triangle")
                                .font(.headline).foregroundStyle(.primary)
                        }
                        controls
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PracticeKeyboard(theme: theme, lettersLayout: lettersLayout, showsNumberRow: typing.showsNumberRow,
                                 labelCase: typing.labelCase,
                                 hiddenKeyIDs: PracticeScreen.hasHomeIndicator ? hiddenGlobeKeys : [],
                                 stripHeight: strip, trailWidth: typing.swipeTrailWidth,
                                 onSwipe: swiped, onProblem: problem)
                    .frame(height: total)
                    .ignoresSafeArea(.container, edges: .horizontal)
                    .disabled(session.isFinished)
            }
        }
        .onChange(of: session.word) { _, word in
            if let word { UIAccessibility.post(notification: .announcement, argument: "Swipe the word \(word)") }
        }
        .onChange(of: session.message) { _, message in
            if let message { UIAccessibility.post(notification: .announcement, argument: message) }
        }
        .onAppear {
            if let word = session.word, UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .announcement, argument: "Swipe the word \(word)")
            }
        }
    }

    private var hiddenGlobeKeys: Set<String> {
        Set(lettersLayout.rows.joined().filter { $0.action == .nextKeyboard }.map(\.id))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button("Skip this word") { session.skip() }
                .disabled(session.word == nil)
            Button("Redo last word") { session.redoLast() }
                .disabled(!session.canRedo)
            Button("Stop and see result") { finish() }
                .disabled(session.swipes.isEmpty && !session.hasSavedSwipes)
            if session.swipes.isEmpty, session.hasSavedSwipes {
                Text("Stop and see result shows your last practice.").font(.footnote).foregroundStyle(.secondary)
            }
            if session.isFinished {
                Button("Start again") { session.startAgain() }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .frame(maxWidth: .infinity)
    }

    private func swiped(_ capture: PracticeCapture) {
        session.record(capture)
        if session.isFinished { finish() }
    }

    private func problem(_ kind: PracticeProblem) {
        switch kind {
        case .severalFingers: session.say("More than one finger touched, so that swipe was not counted. Try again with one finger.")
        case .tooShort: session.say("Slide through the letters")
        case .slid, .offTheKeys: break
        }
    }

    private func finish() {
        Task {
            // A fresh run sets the correction to what it recommends. Looking at an old result doesn't.
            let fresh = session.startedFresh
            let earlier = model.settings.typing.swipeOffset
            turnedOffEarlierCorrection = false
            if let result = await session.finish(), fresh, result.enoughSwipes {
                turnedOffEarlierCorrection = SwipePracticeWords.turnsOffEarlierCorrection(earlier: earlier, recommended: result.recommended)
                model.edit { $0.typing.swipeOffset = result.recommended }
            }
        }
    }

    // MARK: Result

    private func resultList(_ result: SwipePracticeResult) -> some View {
        let applied = typing.swipeOffset
        return Form {
            Section {
                if result.enoughSwipes {
                    Text("\(result.rightWithout) of \(result.swipes) words came out right, as you swiped them.")
                    Text("With the correction, \(result.rightWithCorrection) of \(result.swipes) would have come out right. This is checked on swipes the correction wasn't worked out from.")
                    Text(SwipePracticeWords.describe(result.offset))
                        .font(.headline)
                } else {
                    Text("You swiped \(result.swipes) \(result.swipes == 1 ? "word" : "words"). At least \(SwipePractice.minimumSwipes) are needed to find out where you land. Nothing was changed.")
                    Button("Keep practising") { session.closeResult() }
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Result")
            }

            if result.enoughSwipes {
                Section {
                    if result.hasUsefulCorrection || !applied.isZero {
                        Toggle(isOn: Binding(
                            get: { !model.settings.typing.swipeOffset.isZero },
                            set: { on in model.edit { $0.typing.swipeOffset = on ? result.recommended : .zero } })) {
                            Text("Use this correction").frame(minHeight: 44)
                        }
                        .disabled(!result.hasUsefulCorrection && applied.isZero)
                        Text("The keyboard moves each swipe back by this much before it reads it. Tapping and the trail behind your finger are not changed.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text(turnedOffEarlierCorrection
                             ? "No correction would help. Correcting these swipes did not fix enough words. Your earlier correction has been turned off."
                             : "No correction would help. Correcting these swipes did not fix enough words, so nothing is changed.")
                    }
                } header: {
                    Text("Correction")
                }

                if !result.stillWrong.isEmpty {
                    Section {
                        ForEach(result.stillWrong, id: \.word) { miss in
                            Text(SwipePracticeWords.missLine(miss)).frame(minHeight: 44, alignment: .leading)
                        }
                    } header: {
                        Text("Words that came out wrong")
                    } footer: {
                        Text(result.hasUsefulCorrection ? "With the correction." : "As you swiped them.")
                    }
                }
            }

            Section {
                Button("Practise again") { session.startAgain() }
                    .frame(minHeight: 44)
                Button("Delete practice swipes", role: .destructive) { confirmsDelete = true }
                    .frame(minHeight: 44)
            } footer: {
                Text("Practice swipes stay in this app on this phone. They are only the practice words, never what you type, and are not in your backup file.")
            }
        }
        .confirmationDialog("Delete practice swipes?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete and turn the correction off", role: .destructive) {
                session.deleteEverything()
                model.edit { $0.typing.swipeOffset = .zero }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
    }
}
