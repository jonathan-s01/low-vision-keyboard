import CoreGraphics
import KeyboardCore
import XCTest

/// Guards for the More page: nothing of it may sit above the page's own top edge or leave a gap there.
final class PageCoverageTests: XCTestCase {
    func testMoreKeysStartInsideThePageAndTheTopRowIsNotPushedDown() {
        let sizes: [(CGSize, CGSize)] = [
            (CGSize(width: 430, height: 341), CGSize(width: 430, height: 287)),
            (CGSize(width: 375, height: 260), CGSize(width: 375, height: 216)),
            (CGSize(width: 852, height: 200), CGSize(width: 852, height: 160)),
        ]
        for (page, letters) in sizes {
            let frames = PageKeyFrames.make(letters: .letters, size: letters, spacing: 4, showsNumberRow: false,
                                            numberRowGap: 0, pageHeight: page.height)
            let layout = ToolsPageLayout.make(page: page, frames: frames, showsNextKeyboard: true)
            XCTAssertEqual(layout.visible.minY, 0, "the keys' scroll area starts at the page's top edge")
            for rect in layout.pad + layout.utility + layout.speak {
                XCTAssertGreaterThanOrEqual(rect.minY, 0)
                XCTAssertLessThanOrEqual(rect.maxY, page.height)
            }
            // Spare room is split above and below the pad, so the first row is near the top, never a
            // strip's height of empty room plus more.
            XCTAssertLessThan(layout.pad[0].minY, page.height * 0.2, "\(page)")
            XCTAssertLessThan(layout.speak[0].minY, 20)
        }
    }
}
