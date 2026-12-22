import CoreGraphics
import Foundation
import KeyboardCore

/// One loaded copy of the word list, shared by swipe typing and autocorrect.
/// It loads off the main thread, only when needed, and can be dropped on a memory warning.
/// Without a usable decoder, swipes find nothing and autocorrect does nothing.
final class WordStore: @unchecked Sendable {
    private let decodeQueue = DispatchQueue(label: "keyboard.swipe", qos: .userInitiated)
    private let correctorQueue = DispatchQueue(label: "keyboard.corrector", qos: .utility)
    private let lock = NSLock()
    private var decoder: TemplateSwipeDecoder?
    private var corrector: Autocorrector?
    private var suggester: WordSuggester?
    private var buildingSuggester = false
    /// Called on the main thread when the suggestion index has finished building.
    var onSuggesterReady: (@Sendable () -> Void)?
    private var decoderFailed = false
    private var buildingCorrector = false
    private var generation = 0
    private var extraWords: [String] = []

    /// The person's own words and names. A change drops the loaded lists so they are rebuilt.
    func setExtraWords(_ words: [String]) {
        lock.lock()
        let changed = words != extraWords
        extraWords = words
        lock.unlock()
        if changed { unload() }
    }

    /// Starts loading the decoder away from the main thread.
    func warmUp() {
        decodeQueue.async { [self] in _ = loadedDecoder() }
    }

    /// The corrector when it is ready. Otherwise starts building it and returns nil, so
    /// typing never waits.
    func readyCorrector() -> Autocorrector? {
        lock.lock()
        defer { lock.unlock() }
        if let corrector { return corrector }
        if !buildingCorrector, !decoderFailed {
            buildingCorrector = true
            let started = generation
            decodeQueue.async { [self] in
                let decoder = loadedDecoder()
                correctorQueue.async { [self] in buildCorrector(from: decoder, generation: started) }
            }
        }
        return nil
    }

    /// The suggestion index when it is ready. Otherwise starts building it and returns nil.
    func readySuggester() -> WordSuggester? {
        lock.lock()
        defer { lock.unlock() }
        if let suggester { return suggester }
        if !buildingSuggester, !decoderFailed {
            buildingSuggester = true
            let started = generation
            decodeQueue.async { [self] in
                let decoder = loadedDecoder()
                correctorQueue.async { [self] in buildSuggester(from: decoder, generation: started) }
            }
        }
        return nil
    }

    private func buildSuggester(from decoder: TemplateSwipeDecoder?, generation started: Int) {
        let built = decoder.map { WordSuggester(decoder: $0) }
        lock.lock()
        var ready = false
        if started == generation {
            suggester = built
            buildingSuggester = false
            ready = built != nil
        }
        let notify = onSuggesterReady
        lock.unlock()
        if ready, let notify { DispatchQueue.main.async { notify() } }
    }

    func unload() {
        lock.lock()
        decoder = nil
        corrector = nil
        suggester = nil
        buildingSuggester = false
        decoderFailed = false
        buildingCorrector = false
        generation += 1
        lock.unlock()
    }

    func decode(path: [CGPoint], times: [TimeInterval], letterCenters: [Character: CGPoint], keyWidth: Double, limit: Int,
                previousWord: String? = nil, rejected: [String] = [],
                completion: @escaping @MainActor @Sendable ([SwipeCandidate]) -> Void) {
        decodeQueue.async { [self] in
            let result = loadedDecoder()?.candidates(for: path, times: times, letterCenters: letterCenters,
                                                     keyWidth: keyWidth, limit: limit,
                                                     previousWord: previousWord) ?? []
            let ranked = SwipeRetry.rerank(result, rejected: rejected)
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(ranked) } }
        }
    }

    private func loadedDecoder() -> TemplateSwipeDecoder? {
        lock.lock()
        if let decoder {
            lock.unlock()
            return decoder
        }
        if decoderFailed {
            lock.unlock()
            return nil
        }
        let extra = extraWords
        let started = generation
        lock.unlock()
        let made = try? TemplateSwipeDecoder.bundled(extraWords: extra)
        lock.lock()
        defer { lock.unlock() }
        // Words changed while loading: use this once, and load again next time.
        if started != generation { return made }
        if let made { decoder = made } else { decoderFailed = true }
        return decoder
    }

    private func buildCorrector(from decoder: TemplateSwipeDecoder?, generation started: Int) {
        guard let decoder else { return }
        let entries = zip(decoder.words, decoder.logCounts).map { (word: $0, logCount: Double($1)) }
        let built = Autocorrector(words: entries, neverSuggest: decoder.neverSuggest)
        lock.lock()
        // A build for an older word list must not clear the flag of the one now running.
        if started == generation {
            corrector = built
            buildingCorrector = false
        }
        lock.unlock()
    }
}
