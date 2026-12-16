import CoreGraphics
import KeyboardCore
import XCTest

final class EmojiLayoutTests: XCTestCase {
    private let cases: [(page: CGSize, letters: CGSize, number: Bool)] = [
        (CGSize(width: 430, height: 341), CGSize(width: 430, height: 287), false),
        (CGSize(width: 430, height: 341), CGSize(width: 430, height: 341), true),
        (CGSize(width: 375, height: 260), CGSize(width: 375, height: 216), false),
        (CGSize(width: 852, height: 200), CGSize(width: 852, height: 160), false),
        (CGSize(width: 1024, height: 400), CGSize(width: 1024, height: 340), false),
    ]

    private func frames(_ item: (page: CGSize, letters: CGSize, number: Bool)) -> PageKeyFrames {
        PageKeyFrames.make(letters: .letters, size: item.letters, spacing: 4, showsNumberRow: item.number,
                           numberRowGap: item.number ? 10 : 0, pageHeight: item.page.height)!
    }

    func testEmojiPageKeepsDeleteReturnAndGlobeInPlaceAndFillsTheRest() {
        for item in cases {
            let keys = frames(item)
            for globe in [false, true] {
                let layout = EmojiPageLayout.make(page: item.page, frames: keys, showsGlobe: globe)
                XCTAssertEqual(layout.delete, keys.delete)
                XCTAssertEqual(layout.globe, keys.back)
                XCTAssertEqual(layout.search, keys.returnKey, "search is under delete, where return is")
                XCTAssertEqual(layout.returnKey, keys.tools)
                let room = CGRect(origin: .zero, size: item.page)
                for rect in [layout.grid, layout.recents, layout.categories, layout.search, layout.returnKey] {
                    XCTAssertTrue(room.insetBy(dx: -0.5, dy: -0.5).contains(rect), "\(rect) outside \(item.page)")
                }
                // The grid and recents never cover delete or the bottom row.
                XCTAssertFalse(layout.grid.intersects(keys.delete))
                XCTAssertFalse(layout.recents.intersects(keys.delete))
                XCTAssertLessThanOrEqual(layout.grid.maxY, keys.bottomRow.minY + 0.001)
                XCTAssertLessThanOrEqual(layout.recents.maxY, keys.delete.minY)
                XCTAssertFalse(layout.grid.intersects(layout.recents))
                // The categories sit between the globe (when shown) and return, level with the bottom row.
                XCTAssertGreaterThan(layout.categories.width, 80, "\(item.page)")
                XCTAssertLessThanOrEqual(layout.categories.maxX, keys.tools.minX)
                if globe { XCTAssertGreaterThan(layout.categories.minX, keys.back.maxX) }
                else { XCTAssertEqual(layout.categories.minX, keys.back.minX) }
                XCTAssertEqual(layout.categories.minY, keys.back.minY)
                XCTAssertEqual(layout.categories.height, keys.back.height)
            }
        }
        XCTAssertEqual(EmojiPageLayout.make(page: .zero, frames: nil, showsGlobe: true).grid, .zero)
    }

    func testRecentsColumnHoldsWholeSquareCells() {
        for item in cases {
            let layout = EmojiPageLayout.make(page: item.page, frames: frames(item), showsGlobe: false)
            let count = EmojiPageLayout.recentsCapacity(in: layout.recents)
            XCTAssertGreaterThanOrEqual(count, 1, "\(item.page)")
            let used = CGFloat(count) * EmojiPageLayout.recentsCellHeight(in: layout.recents) + CGFloat(max(count - 1, 0)) * EmojiPageLayout.gap
            XCTAssertLessThanOrEqual(used, layout.recents.height + 0.001)
        }
        XCTAssertEqual(EmojiPageLayout.recentsCapacity(in: .zero), 0)
    }

    func testGridAlwaysHasAColumn() {
        for width: CGFloat in [0, 30, 200, 330, 900] {
            for size: CGFloat in [20, 44, 80] {
                let grid = EmojiPageLayout.gridColumns(width: width, emojiSize: size)
                XCTAssertGreaterThanOrEqual(grid.count, 1)
                XCTAssertGreaterThanOrEqual(grid.side, 20)
            }
        }
        XCTAssertGreaterThan(EmojiPageLayout.gridColumns(width: 330, emojiSize: 32).count,
                             EmojiPageLayout.gridColumns(width: 330, emojiSize: 60).count)
    }

    /// The bug: dragging the category bar sideways could move it up, hiding every symbol.
    func testCategoryBarNeverScrollsUpOrDownAndStaysInRange() {
        let content = CategoryBarMath.contentSize(count: 10, buttonWidth: 52, gap: 6, height: 48)
        let bounds = CGSize(width: 200, height: 48)
        for y: CGFloat in [-80, -1, 0, 1, 34, 300] {
            for x: CGFloat in [-50, 0, 120, 10_000] {
                let offset = CategoryBarMath.clamped(CGPoint(x: x, y: y), content: content, bounds: bounds)
                XCTAssertEqual(offset.y, 0)
                XCTAssertGreaterThanOrEqual(offset.x, 0)
                XCTAssertLessThanOrEqual(offset.x, content.width - bounds.width)
            }
        }
        // A bar that fits doesn't scroll at all.
        XCTAssertEqual(CategoryBarMath.clamped(CGPoint(x: 40, y: 9), content: CGSize(width: 100, height: 48),
                                               bounds: CGSize(width: 200, height: 48)), .zero)
        let frames = CategoryBarMath.buttonFrames(count: 10, buttonWidth: 52, gap: 6, height: 48)
        XCTAssertEqual(frames.last!.maxX + 6, content.width)
        for frame in frames { XCTAssertEqual(frame.minY, 0); XCTAssertEqual(frame.height, 48) }
    }

    func testSearchKeysUseTheLettersPageFramesAndTheTopAreaIsSplitInThirds() {
        for item in cases {
            // The keyboard grows while searching.
            let page = CGSize(width: item.page.width, height: item.page.height + 120)
            let keys = PageKeyFrames.make(letters: .letters, size: item.letters, spacing: 4, showsNumberRow: item.number,
                                          numberRowGap: item.number ? 10 : 0, pageHeight: page.height)!
            let layout = EmojiSearchLayout.make(page: page, frames: keys)
            let byID = Dictionary(uniqueKeysWithValues: layout.keys.map { ($0.key.id, $0.frame) })
            for id in ["q", "p", "a", "l", "z", "m"] { XCTAssertEqual(byID[id], keys.all[id], id) }
            // Delete, Cancel (ABC) and Done (return) are exactly where the letters page has them.
            XCTAssertEqual(byID["backspace"], keys.delete)
            XCTAssertEqual(byID["cancel"], keys.back)
            XCTAssertEqual(byID["return"], keys.returnKey)
            XCTAssertEqual(layout.cancel, keys.back)
            XCTAssertEqual(layout.done, keys.returnKey)
            XCTAssertEqual(layout.keys.count, 26 + 4)
            // Keys don't overlap.
            for (index, key) in layout.keys.enumerated() {
                for other in layout.keys[(index + 1)...] { XCTAssertFalse(key.frame.intersects(other.frame), "\(key.key.id) \(other.key.id)") }
            }
            // The top area sits above the keys. The emoji take the left two thirds, the query the right third.
            XCTAssertGreaterThan(layout.top.height, 40)
            XCTAssertLessThanOrEqual(layout.top.maxY, byID["q"]!.minY)
            XCTAssertEqual(layout.results.minX, 0)
            XCTAssertEqual(layout.results.maxX, page.width * 2 / 3, accuracy: 4)
            XCTAssertGreaterThan(layout.query.minX, layout.results.maxX)
            XCTAssertEqual(layout.query.maxX, page.width, accuracy: 4)
            // Space fills the bottom row between the two.
            XCTAssertGreaterThan(byID["space"]!.width, 100)
            // Local geometry hits the right key.
            let geometry = layout.geometry(page: page)
            let area = layout.keyArea(page: page)
            let point = CGPoint(x: byID["q"]!.midX, y: byID["q"]!.midY - area.minY)
            XCTAssertEqual(geometry.key(at: point)?.key.id, "q")
        }
        XCTAssertEqual(EmojiSearchLayout.make(page: .zero, frames: nil), EmojiSearchLayout())
    }

    func testSearchGrowsTheKeyboardButNeverPastTheScreen() {
        let normal = EmojiSearchLayout.extraHeight(lettersHeight: 287, currentHeight: 341, screenHeight: 932, emojiSize: 32)
        XCTAssertGreaterThan(normal, 100)
        XCTAssertEqual(EmojiSearchLayout.extraHeight(lettersHeight: 287, currentHeight: 600, screenHeight: 932, emojiSize: 32), 0)
        let landscape = EmojiSearchLayout.extraHeight(lettersHeight: 160, currentHeight: 200, screenHeight: 393, emojiSize: 32)
        XCTAssertLessThanOrEqual(200 + landscape, 393 * 0.62 + 0.001)
        // The room gained is the same however big the emoji are, up to the limit.
        let bigger = EmojiSearchLayout.extraHeight(lettersHeight: 287, currentHeight: 341, screenHeight: 932, emojiSize: 60)
        XCTAssertGreaterThanOrEqual(bigger, normal)
    }

    func testEmojiKeyboardHeightFollowsItsOwnSetting() {
        let phone = CGSize(width: 430, height: 932)
        let normal = KeyboardSizing.emojiHeight(screen: phone, fraction: 0.4, isPad: false)
        XCTAssertEqual(normal, 932 * 0.4, accuracy: 0.001)
        XCTAssertGreaterThan(KeyboardSizing.emojiHeight(screen: phone, fraction: 0.6, isPad: false), normal)
        XCTAssertLessThanOrEqual(KeyboardSizing.emojiHeight(screen: phone, fraction: 2, isPad: false), 480)
        XCTAssertGreaterThanOrEqual(KeyboardSizing.emojiHeight(screen: phone, fraction: 0, isPad: false), 216)
        XCTAssertGreaterThanOrEqual(KeyboardSizing.emojiHeight(screen: CGSize(width: 852, height: 393), fraction: 0.25, isPad: false), 160)
    }

    /// VoiceOver may type a key by activating it or by sending a touch. Either way, one key types once.
    func testAKeyTypedTwoWaysAtOnceTypesOnce() {
        var deduper = CommitDeduper()
        XCTAssertTrue(deduper.shouldCommit(id: "a", source: .accessibility, at: 10))
        XCTAssertFalse(deduper.shouldCommit(id: "a", source: .touch, at: 10.05))
        // A different key, or a later press, is always typed.
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .touch, at: 10.06))
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .accessibility, at: 11))
        // The same source twice is a real double tap.
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .accessibility, at: 11.01))
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .touch, at: 11.02) == false)
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .touch, at: 12))
        XCTAssertTrue(deduper.shouldCommit(id: "b", source: .touch, at: 12.05))
    }
}
