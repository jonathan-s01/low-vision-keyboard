import KeyboardCore
import SwiftUI
import UIKit

/// A key to tap, with what it is called on this person's keyboard.
struct TapPrompt: Equatable {
    var target: TapTarget
    var label: String
    var spoken: String

    var text: String { TapPracticeWords.prompt(label: label, spoken: spoken, page: target.page) }
    /// Big on screen: the letter or symbol itself.
    var shown: String { label.count == 1 && label.first?.isLetter == true ? label.uppercased() : label }
}

/// One run of tap practice: which key is next, the taps so far and the result.
@MainActor
@Observable
final class TapPracticeSession {
    private(set) var data: TapPracticeData
    private(set) var prompts: [TapPrompt] = []
    private(set) var index = 0
    private(set) var message: String?
    private(set) var result: TapPracticeResult?
    /// False while only an earlier run's saved taps are held.
    private(set) var startedFresh = false
    private var history: [(index: Int, hadTap: Bool)] = []
    @ObservationIgnored private let store = TapPracticeStore.standard()

    init() {
        data = store?.load() ?? TapPracticeData()
    }

    /// The keys to tap, from the layouts this person has. Starts over only if the list changed.
    func use(_ layouts: [KeyboardPage: KeyboardLayout]) {
        var list: [TapPrompt] = []
        for target in TapPracticeWords.available(in: layouts) {
            guard let key = layouts[target.page]?.rows.joined().first(where: { $0.id == target.keyID }) else { continue }
            list.append(TapPrompt(target: target, label: key.label, spoken: key.spokenName))
        }
        guard list != prompts else { return }
        prompts = list
        if !startedFresh { index = 0; history = [] }
    }

    var prompt: TapPrompt? { prompts.indices.contains(index) ? prompts[index] : nil }
    var canRedo: Bool { !history.isEmpty }
    var isFinished: Bool { !prompts.isEmpty && index >= prompts.count }
    var hasSavedTaps: Bool { !data.isEmpty }
    var progressText: String {
        guard prompt != nil else { return "All \(prompts.count) keys done" }
        return "Key \(index + 1) of \(prompts.count)"
    }

    func say(_ text: String?) { message = text }

    func record(_ capture: TapCapture) {
        guard let prompt, capture.grid.page == prompt.target.page.rawValue else { return }
        beginFreshIfNeeded()
        if !data.grids.contains(where: { $0.page == capture.grid.page }) { data.grids.append(capture.grid) }
        data.taps.append(PracticeTap(page: prompt.target.page, key: prompt.target.keyID, point: capture.point))
        history.append((index, true))
        index += 1
        message = nil
    }

    func skip() {
        guard prompt != nil else { return }
        beginFreshIfNeeded()
        history.append((index, false))
        index += 1
        message = nil
    }

    func redoLast() {
        guard let last = history.popLast() else { return }
        if last.hadTap { data.taps.removeLast() }
        index = last.index
        message = nil
    }

    func startAgain() {
        data = TapPracticeData()
        history = []
        index = 0
        message = nil
        result = nil
        startedFresh = true
    }

    func closeResult() { result = nil }

    /// A new run starts from nothing. The taps of an earlier run stay saved until this one is done.
    private func beginFreshIfNeeded() {
        if !startedFresh { data = TapPracticeData(); startedFresh = true }
    }

    /// Saves the taps and works out the result.
    func finish() -> TapPracticeResult {
        let found = TapPractice.analyse(data)
        // A run with too few taps never replaces the saved one.
        if found.enoughTaps { try? store?.save(data) }
        result = found
        return found
    }

    func deleteEverything() {
        store?.delete()
        startAgain()
    }
}

struct TapPracticeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var session = TapPracticeSession()
    @State private var confirmsDelete = false
    @State private var turnedOffEarlierCorrection = false
    @ScaledMetric(relativeTo: .largeTitle) private var keySize = 96.0

    var body: some View {
        Group {
            if let result = session.result {
                resultList(result)
            } else {
                practice
            }
        }
        .navigationTitle("Tap practice")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Practice

    private var typing: TypingSettings { model.settings.typing }

    private var theme: Theme {
        let base = model.settings.theme(isDark: colorScheme == .dark)
        return UIAccessibility.isBoldTextEnabled ? base.boldened() : base
    }

    private var lettersLayout: KeyboardLayout { typing.layout(for: .letters) ?? .letters }

    private var layouts: [KeyboardPage: KeyboardLayout] {
        [.letters: lettersLayout,
         .numbers: typing.layout(for: .numbers) ?? .numbers,
         .symbols: typing.layout(for: .symbols) ?? .symbols]
    }

    private var practice: some View {
        GeometryReader { proxy in
            let screen = PracticeScreen.size(fallback: proxy.size)
            let rows = lettersLayout.rows.count + (typing.showsNumberRow ? 1 : 0)
            let total = KeyboardSizing.height(screen: screen, fraction: typing.heightFraction,
                                              isPad: PracticeScreen.isPad, rows: rows,
                                              stripShown: typing.showsPreviewStrip)
            let strip = KeyboardSizing.stripHeight(total: total, shown: typing.showsPreviewStrip)
            let page = session.prompt?.target.page ?? .letters
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let prompt = session.prompt {
                            Text("Tap the key shown on the keyboard below, as you would to type. Use one finger. Nothing is typed. Skip any key you can't find.")
                            Text(session.progressText).font(.headline)
                            Text(prompt.shown)
                                .font(.system(size: keySize, weight: .bold))
                                .minimumScaleFactor(0.4)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .accessibilityLabel(prompt.text)
                            if prompt.target.page != .letters || prompt.shown.count > 1 {
                                Text(subtitle(prompt))
                                    .font(.title3)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .accessibilityHidden(true)
                            }
                        } else if session.isFinished {
                            Text("That was the last key. Choose Stop and see result.").font(.headline)
                        } else {
                            Text("There are no keys to practise on this keyboard layout.").font(.headline)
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
                                 stripHeight: strip, trailWidth: 0,
                                 onProblem: problem,
                                 mode: .tap, page: page,
                                 pageLayout: pageLayout(page, gridHeight: total - strip, rows: rows),
                                 tapsOnTouchDown: typing.typesOnTouch, onTap: tapped)
                    .frame(height: total)
                    .ignoresSafeArea(.container, edges: .horizontal)
                    .disabled(session.prompt == nil)
            }
        }
        .onAppear {
            session.use(layouts)
            if let prompt = session.prompt, UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .announcement, argument: prompt.text)
            }
        }
        .onChange(of: session.prompt) { _, prompt in
            if let prompt { UIAccessibility.post(notification: .announcement, argument: prompt.text) }
        }
        .onChange(of: session.message) { _, message in
            if let message { UIAccessibility.post(notification: .announcement, argument: message) }
        }
    }

    private func subtitle(_ prompt: TapPrompt) -> String {
        switch prompt.target.page {
        case .numbers: "\(prompt.spoken), on the numbers page"
        case .symbols: "\(prompt.spoken), on the symbols page"
        default: prompt.spoken
        }
    }

    /// The page as the real keyboard draws it, including the numbers page dropping a row when it is short.
    private func pageLayout(_ page: KeyboardPage, gridHeight: Double, rows: Int) -> KeyboardLayout {
        guard page == .numbers else { return layouts[page] ?? lettersLayout }
        return KeyboardLayout.numbersLayout(letterRowHeight: gridHeight / Double(max(rows, 1)),
                                            arrangement: typing.arrangement, custom: typing.customLayouts)
    }

    private var hiddenGlobeKeys: Set<String> {
        Set(lettersLayout.rows.joined().filter { $0.action == .nextKeyboard }.map(\.id))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button("Skip this key") { session.skip() }
                .disabled(session.prompt == nil)
            Button("Redo last key") { session.redoLast() }
                .disabled(!session.canRedo)
            Button("Stop and see result") { finish() }
                .disabled(session.data.isEmpty && !session.hasSavedTaps)
            if session.data.isEmpty, session.hasSavedTaps {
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

    private func tapped(_ capture: TapCapture) {
        session.record(capture)
        if session.isFinished { finish() }
    }

    private func problem(_ kind: PracticeProblem) {
        switch kind {
        case .severalFingers: session.say("More than one finger touched, so that tap was not counted. Try again with one finger.")
        case .slid: session.say("Your finger slid, so that tap was not counted. Tap and lift.")
        case .offTheKeys: session.say("Tap on the keys below.")
        case .tooShort: break
        }
    }

    private func finish() {
        // A fresh run sets the correction to what it recommends. Looking at an old result doesn't.
        let fresh = session.startedFresh
        let earlier = model.settings.typing.tapCorrection
        turnedOffEarlierCorrection = false
        let result = session.finish()
        if fresh, result.enoughTaps {
            turnedOffEarlierCorrection = TapPracticeWords.turnsOffEarlierCorrection(earlier: earlier, recommended: result.recommended)
            model.edit { $0.typing.tapCorrection = result.recommended }
        }
    }

    // MARK: Result

    private func resultList(_ result: TapPracticeResult) -> some View {
        let applied = typing.tapCorrection
        return Form {
            Section {
                if result.enoughTaps {
                    Text("\(result.wrongWithout) of \(result.taps) taps hit the wrong key, as you tapped them.")
                    Text("With the correction, \(result.wrongWithCorrection) of \(result.taps) would have. This is checked on taps the correction wasn't worked out from.")
                    Text(TapPracticeWords.describe(result.offset))
                        .font(.headline)
                } else {
                    Text("You tapped \(result.taps) \(result.taps == 1 ? "key" : "keys"). At least \(TapPractice.minimumTaps) are needed to find out where you land. Nothing was changed.")
                    Button("Keep practising") { session.closeResult() }
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Result")
            }

            if result.enoughTaps {
                Section {
                    ForEach(TapPracticeWords.areaLines(result), id: \.self) { line in
                        Text(line).frame(minHeight: 44, alignment: .leading)
                    }
                } header: {
                    Text("Where you land, by area")
                } footer: {
                    Text("Down on the screen is low. The correction is only worked out for each area if that clearly helps more than one amount for the whole keyboard.")
                }

                Section {
                    if result.hasUsefulCorrection || !applied.isZero {
                        Toggle(isOn: Binding(
                            get: { !model.settings.typing.tapCorrection.isZero },
                            set: { on in model.edit { $0.typing.tapCorrection = on ? result.recommended : .zero } })) {
                            Text("Use this correction").frame(minHeight: 44)
                        }
                        .disabled(!result.hasUsefulCorrection && applied.isZero)
                        Text(TapPracticeWords.describe(result.hasUsefulCorrection ? result.recommended : applied))
                        Text(result.kind == .byArea
                             ? "Your taps land differently in different parts of the keyboard, so the amount changes smoothly across it."
                             : "The keyboard moves where your finger landed back by this much before it decides which key you hit. Swipes and drawing the keys are not changed.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text(turnedOffEarlierCorrection
                             ? "No correction would help. Correcting these taps did not fix enough of them. Your earlier correction has been turned off."
                             : "No correction would help. Correcting these taps did not fix enough of them, so nothing is changed.")
                    }
                } header: {
                    Text("Correction")
                }

                if !result.stillWrong.isEmpty {
                    Section {
                        ForEach(Array(result.stillWrong.enumerated()), id: \.offset) { _, miss in
                            Text(TapPracticeWords.missLine(miss)).frame(minHeight: 44, alignment: .leading)
                        }
                    } header: {
                        Text("Taps that hit the wrong key")
                    } footer: {
                        Text(result.hasUsefulCorrection ? "With the correction." : "As you tapped them.")
                    }
                }

                if !result.hitByMistake.isEmpty {
                    Section {
                        ForEach(result.hitByMistake, id: \.label) { item in
                            Text(TapPracticeWords.mistakeLine(label: item.label, count: item.count))
                                .frame(minHeight: 44, alignment: .leading)
                        }
                    } header: {
                        Text("Keys you hit by mistake most")
                    }
                }
            }

            Section {
                Button("Practise again") { session.startAgain() }
                    .frame(minHeight: 44)
                Button("Delete practice taps", role: .destructive) { confirmsDelete = true }
                    .frame(minHeight: 44)
            } footer: {
                Text("Practice taps stay in this app on this phone. They are only where your finger landed for the keys shown, never what you type, and are not in your backup file.")
            }
        }
        .confirmationDialog("Delete practice taps?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete and turn the correction off", role: .destructive) {
                session.deleteEverything()
                model.edit { $0.typing.tapCorrection = .zero }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
    }
}
