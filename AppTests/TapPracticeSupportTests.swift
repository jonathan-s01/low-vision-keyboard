import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class TapPracticeSupportTests: XCTestCase {
    private func sample() -> TapPracticeData {
        let letters = KeyboardGeometry(layout: .letters, size: CGSize(width: 430, height: 320), spacing: 6)
        let q = letters.keys.first { $0.key.id == "q" }!
        return TapPracticeData(grids: [TapGrid(page: .letters, geometry: letters)],
                               taps: [PracticeTap(page: .letters, key: "q", point: CGPoint(x: q.frame.midX + 4, y: q.frame.midY))])
    }

    func testStoreSavesLoadsAndDeletes() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = TapPracticeStore(fileURL: url)
        XCTAssertTrue(store.load().isEmpty)
        let data = sample()
        try store.save(data)
        XCTAssertEqual(store.load(), data)
        store.delete()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(store.load().isEmpty)
    }

    func testStoreKeepsOnlyOurOwnTargets() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = TapPracticeStore(fileURL: url)
        var data = sample()
        data.taps.append(PracticeTap(page: .letters, key: "secret", point: .zero))
        data.taps.append(PracticeTap(page: .tools, key: "q", point: .zero))
        data.grids.append(TapGrid(page: .savedText, geometry: KeyboardGeometry(size: .zero, keys: [])))
        try store.save(data)
        let loaded = store.load()
        XCTAssertEqual(loaded.taps.count, 1)
        XCTAssertEqual(loaded.grids.map(\.page), ["letters"])
    }

    func testSavingNothingRemovesTheFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = TapPracticeStore(fileURL: url)
        try store.save(sample())
        try store.save(TapPracticeData())
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testBackupClampsTheTapCorrection() {
        var typing = TypingSettings()
        typing.tapCorrection = TapCorrection(x: [5, -5, 0.1], y: [0.2])
        let cleaned = BackupFile.sanitized(typing).tapCorrection
        XCTAssertEqual(cleaned, TapCorrection(x: [0.4, -0.4, 0.1], y: [0.2, 0, 0, 0]))
        typing.tapCorrection = TapCorrection(x: [.nan, .infinity, 0], y: [])
        XCTAssertTrue(BackupFile.sanitized(typing).tapCorrection.isZero)
    }

    func testPracticeKeysThatThePersonsLayoutsHave() {
        let all: [KeyboardPage: KeyboardLayout] = [.letters: .letters, .numbers: .numbers, .symbols: .symbols]
        XCTAssertEqual(TapPracticeWords.available(in: all), TapPractice.targets)
        let none = TapPracticeWords.available(in: [.letters: .letters])
        XCTAssertEqual(none.count, TapPractice.targets.filter { $0.page == .letters }.count)
    }

    func testWordsForWhereTheyLand() {
        XCTAssertEqual(TapPracticeWords.sideways(0.25), "about a quarter of a key to the right")
        XCTAssertEqual(TapPracticeWords.vertical(-0.4), "nearly half a key high")
        XCTAssertNil(TapPracticeWords.sideways(0.03))
        XCTAssertEqual(TapPracticeWords.describe(TapCorrection.uniform(x: 0.25, y: 0)), "Taps are moved back by about a quarter of a key to the right.")
        XCTAssertEqual(TapPracticeWords.describe(TapCorrection(x: [0.2, 0, -0.2], y: [0, 0, 0, 0])),
                       "Taps are moved back by a different amount in different parts of the keyboard.")
        XCTAssertEqual(TapPracticeWords.describe(TapCorrection.zero), "No correction.")
    }

    func testAreaLinesNameEveryAreaAndSayWhenThereAreTooFewTaps() {
        var result = TapPractice.analyse(TapPracticeData())
        XCTAssertEqual(TapPracticeWords.areaLines(result).count, 7)
        XCTAssertTrue(TapPracticeWords.areaLines(result).allSatisfy { $0.hasSuffix("too few taps to say.") })
        result.thirds = [SwipeOffset(x: 0.25, y: 0), nil, SwipeOffset(x: 0, y: 0)]
        let lines = TapPracticeWords.areaLines(result)
        XCTAssertEqual(lines[0], "Left third: you land about a quarter of a key to the right.")
        XCTAssertEqual(lines[2], "Right third: you land close to the middle.")
    }

    func testMissLines() {
        XCTAssertEqual(TapPracticeWords.missLine(.init(aimedAt: "?", hit: "!")), "You aimed for ? and hit !")
        XCTAssertEqual(TapPracticeWords.missLine(.init(aimedAt: "?", hit: nil)), "You aimed for ? and hit no key")
    }

    func testPrompts() {
        XCTAssertEqual(TapPracticeWords.prompt(label: "q", spoken: "q", page: .letters), "Tap Q")
        XCTAssertEqual(TapPracticeWords.prompt(label: "?", spoken: "question mark", page: .numbers),
                       "Tap question mark, on the numbers page")
        XCTAssertEqual(TapPracticeWords.prompt(label: "[", spoken: "left bracket", page: .symbols),
                       "Tap left bracket, on the symbols page")
        XCTAssertEqual(TapPracticeWords.prompt(label: "space", spoken: "space", page: .letters), "Tap space")
    }

    func testTurningOffAnEarlierCorrection() {
        let on = TapCorrection.uniform(x: 0.1, y: 0.1)
        XCTAssertTrue(TapPracticeWords.turnsOffEarlierCorrection(earlier: on, recommended: .zero))
        XCTAssertFalse(TapPracticeWords.turnsOffEarlierCorrection(earlier: .zero, recommended: .zero))
        XCTAssertFalse(TapPracticeWords.turnsOffEarlierCorrection(earlier: on, recommended: on))
    }
}
