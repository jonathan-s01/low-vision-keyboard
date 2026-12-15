import CoreGraphics
import Testing
@testable import KeyboardCore

struct GeometryTests {
    let size = CGSize(width: 430, height: 320)

    @Test func keysStayInsideAndNeverOverlap() {
        for page in [KeyboardPage.letters, .numbers, .symbols] {
            for hidden in [Set<String>(), ["nextKeyboard"]] {
                let geometry = KeyboardGeometry(layout: .layout(for: page)!, size: size, spacing: 4,
                                                showsNumberRow: true, hidden: hidden)
                for (index, placed) in geometry.keys.enumerated() {
                    #expect(CGRect(origin: .zero, size: size).insetBy(dx: -0.01, dy: -0.01).contains(placed.frame))
                    for other in geometry.keys[(index + 1)...] {
                        #expect(!placed.frame.intersects(other.frame))
                    }
                }
            }
        }
    }

    @Test func moreKeyIsAsNarrowAsEmojiAndSpaceTakesTheRest() {
        for hidden in [Set<String>(), ["nextKeyboard"]] {
            let geometry = KeyboardGeometry(layout: .letters, size: size, spacing: 4, hidden: hidden)
            func frame(_ id: String) -> CGRect { geometry.keys.first { $0.key.id == id }!.frame }
            #expect(abs(frame("page.tools").width - frame("page.emoji").width) < 0.001)
            #expect(frame("page.tools").width < frame("return").width)
            #expect(frame("space").width > frame("page.tools").width * 2.5)
            #expect(geometry.keys.first { $0.key.id == "page.tools" }?.key.spokenName == "more")
        }
        let rowWidth = KeyboardLayout.letters.rows.last!.reduce(0) { $0 + $1.width }
        #expect(rowWidth == 10)
    }

    @Test func hidingAKeyKeepsThemePositions() {
        let full = KeyboardGeometry(layout: .letters, size: size, spacing: 4)
        let hidden = KeyboardGeometry(layout: .letters, size: size, spacing: 4, hidden: ["nextKeyboard"])
        func space(_ geometry: KeyboardGeometry) -> PlacedKey { geometry.keys.first { $0.key.id == "space" }! }
        #expect(space(full).position == space(hidden).position)
        #expect(space(hidden).frame.width > space(full).frame.width)
    }

    @Test func numberRowKeepsOtherRowsInPlace() {
        let geometry = KeyboardGeometry(layout: .letters, size: size, spacing: 4, showsNumberRow: true)
        #expect(geometry.keys.first?.position == KeyPosition(row: -1, column: 0))
        #expect(geometry.keys.first { $0.key.id == "q" }?.position == KeyPosition(row: 0, column: 0))
        let one = geometry.keys[0]
        #expect(KeySelector.alternatingRows(odd: true).matches(one.key, at: one.position))
        #expect(KeySelector.row(-1).title == "Number row")
    }

    @Test func gapsBelongToTheNearestKey() {
        let geometry = KeyboardGeometry(layout: .letters, size: size, spacing: 10)
        #expect(geometry.key(at: CGPoint(x: 0, y: 0))?.key.id == "q")
        #expect(geometry.key(at: CGPoint(x: 1, y: 120))?.key.id == "a")
        #expect(geometry.key(at: CGPoint(x: -5, y: 10)) == nil)
        #expect(geometry.letterCenters.count == 26)
    }

    @Test func shortQwertyRowIsCentredWithKeysTheSameSizeAsTheRowAbove() {
        for hidden in [Set<String>(), ["nextKeyboard"]] {
            for width in [320.0, 390.0, 430.0, 1024.0] {
                let geometry = KeyboardGeometry(layout: .letters, size: CGSize(width: width, height: 300),
                                                spacing: 4, hidden: hidden)
                let q = geometry.keys.first { $0.key.id == "q" }!.frame
                let a = geometry.keys.first { $0.key.id == "a" }!.frame
                let l = geometry.keys.first { $0.key.id == "l" }!.frame
                #expect(abs(a.width - q.width) < 0.001)
                #expect(abs(a.minX - (width - 9 * (q.width + 4)) / 2 - 2) < 0.001)
                #expect(abs(a.minX - (width - l.maxX)) < 0.001)
            }
        }
    }

    @Test func numberRowGapSeparatesTheRowAndKeepsEverythingInside() {
        let plain = KeyboardGeometry(layout: .letters, size: size, spacing: 4, showsNumberRow: true)
        let gapped = KeyboardGeometry(layout: .letters, size: size, spacing: 4, showsNumberRow: true, numberRowGap: 12)
        func frame(_ geometry: KeyboardGeometry, _ id: String) -> CGRect { geometry.keys.first { $0.key.id == id }!.frame }
        #expect(plain.dividerY == nil)
        #expect(frame(gapped, "1").minY == frame(plain, "1").minY)
        // The letters start 12 points further down than the rows would without the gap, less the
        // height every row gives up to share the gap.
        let gapBetween = frame(gapped, "q").minY - frame(gapped, "1").maxY
        let plainBetween = frame(plain, "q").minY - frame(plain, "1").maxY
        #expect(abs(gapBetween - plainBetween - 12) < 0.001)
        #expect(abs(frame(gapped, "return").maxY - (size.height - 2)) < 0.001)
        let y = gapped.dividerY!
        #expect(y > frame(gapped, "1").maxY && y < frame(gapped, "q").minY)
        #expect(abs(y - (frame(gapped, "1").maxY + gapBetween / 2)) < 0.001)
        for (index, placed) in gapped.keys.enumerated() {
            #expect(CGRect(origin: .zero, size: size).contains(placed.frame))
            for other in gapped.keys[(index + 1)...] { #expect(!placed.frame.intersects(other.frame)) }
        }
        // Without a number row the gap does nothing, and rows never collapse.
        let none = KeyboardGeometry(layout: .letters, size: size, spacing: 4, numberRowGap: 12)
        #expect(none == KeyboardGeometry(layout: .letters, size: size, spacing: 4))
        let huge = KeyboardGeometry(layout: .letters, size: size, spacing: 4, showsNumberRow: true, numberRowGap: 500)
        #expect(huge.keys.allSatisfy { $0.frame.height > 10 })
    }
}
