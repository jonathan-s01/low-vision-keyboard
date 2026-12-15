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
}
