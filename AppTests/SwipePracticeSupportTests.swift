import KeyboardCore
import XCTest
@testable import AccessibleKeyboard

final class SwipePracticeSupportTests: XCTestCase {
    func testWordsForWhereTheyLand() {
        XCTAssertEqual(SwipePracticeWords.describe(SwipeOffset(x: 0, y: 0.25)), "You land about a quarter of a key low.")
        XCTAssertEqual(SwipePracticeWords.describe(SwipeOffset(x: -0.2, y: -0.4)),
                       "You land nearly half a key high and about a fifth of a key to the left.")
        XCTAssertEqual(SwipePracticeWords.describe(.zero), "You land close to the middle of the keys.")
    }

    func testMissLine() {
        XCTAssertEqual(SwipePracticeWords.missLine(.init(word: "into", cameOutAs: "info")), "into came out as info")
        XCTAssertEqual(SwipePracticeWords.missLine(.init(word: "into", cameOutAs: nil)), "into came out as nothing")
    }

    func testStoreSavesLoadsAndDeletes() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = SwipePracticeStore(fileURL: url)
        XCTAssertTrue(store.load().isEmpty)
        let swipe = PracticeSwipe(word: "into", points: [.zero, CGPoint(x: 1, y: 1)], centers: ["i": .zero], times: [0, 0.1])
        let stranger = PracticeSwipe(word: "secret", points: [], centers: [:], times: [])
        try store.save([swipe, stranger])
        XCTAssertEqual(store.load(), [swipe])
        store.delete()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testBackupClampsTheCorrection() {
        var typing = TypingSettings()
        typing.swipeOffset = SwipeOffset(x: 5, y: -5)
        let cleaned = BackupFile.sanitized(typing).swipeOffset
        XCTAssertEqual(cleaned, SwipeOffset(x: 0.4, y: -0.4))
        typing.swipeOffset = SwipeOffset(x: .nan, y: 0.1)
        XCTAssertEqual(BackupFile.sanitized(typing).swipeOffset, SwipeOffset(x: 0, y: 0.1))
    }
}

final class SwipeCorrectionWordsTests: XCTestCase {
    func testTurningOffAnEarlierCorrection() {
        let on = SwipeOffset(x: 0.1, y: 0.1)
        XCTAssertTrue(SwipePracticeWords.turnsOffEarlierCorrection(earlier: on, recommended: .zero))
        XCTAssertFalse(SwipePracticeWords.turnsOffEarlierCorrection(earlier: .zero, recommended: .zero))
        XCTAssertFalse(SwipePracticeWords.turnsOffEarlierCorrection(earlier: on, recommended: on))
    }
}
