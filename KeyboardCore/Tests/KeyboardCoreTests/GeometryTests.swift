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

    @Test func moreKeyIsNarrowAndSpaceTakesTheRest() {
        for hidden in [Set<String>(), ["nextKeyboard"]] {
            let geometry = KeyboardGeometry(layout: .letters, size: size, spacing: 4, hidden: hidden)
            func frame(_ id: String) -> CGRect { geometry.keys.first { $0.key.id == id }!.frame }
            #expect(geometry.keys.contains { $0.key.id == "page.emoji" } == false)
            #expect(frame("page.tools").width < frame("return").width)
            #expect(frame("space").width > frame("page.tools").width * 3)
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

struct PageAlignmentTests {
    private func frame(_ geometry: KeyboardGeometry, _ id: String) -> CGRect { geometry.keys.first { $0.key.id == id }!.frame }

    /// Every combination the keyboard can be in.
    private var cases: [(letters: KeyboardLayout, number: Bool, gap: Double, spacing: Double, hidden: Set<String>, size: CGSize)] {
        var result: [(KeyboardLayout, Bool, Double, Double, Set<String>, CGSize)] = []
        for letters in [KeyboardLayout.letters, .wideLetters] {
            for number in [false, true] {
                for hidden in [Set<String>(), ["nextKeyboard"]] {
                    for size in [CGSize(width: 430, height: 300), CGSize(width: 320, height: 180), CGSize(width: 1024, height: 420)] {
                        result.append((letters, number, number ? 10 : 0, 4, hidden, size))
                        result.append((letters, number, 0, 10, hidden, size))
                    }
                }
            }
        }
        return result
    }

    @Test func pageSwitchAndDeleteNeverMoveOrResize() {
        for item in cases {
            let letters = KeyboardGeometry(layout: item.letters, size: item.size, spacing: item.spacing,
                                           showsNumberRow: item.number, hidden: item.hidden, numberRowGap: item.gap)
            for page in [KeyboardLayout.numbers, .symbols] {
                let geometry = KeyboardGeometry.page(page, letters: item.letters, size: item.size, spacing: item.spacing,
                                                     showsNumberRow: item.number, hidden: item.hidden,
                                                     numberRowGap: item.gap)
                #expect(frame(geometry, "backspace") == frame(letters, "backspace"))
                // 123 on letters, ABC on the other pages: the bottom left key.
                #expect(frame(geometry, "page.letters") == frame(letters, "page.numbers"))
                for id in ["space", "page.tools", "return"] {
                    #expect(frame(geometry, id) == frame(letters, id))
                }
                if !item.hidden.contains("nextKeyboard") {
                    #expect(frame(geometry, "nextKeyboard") == frame(letters, "nextKeyboard"))
                }
            }
        }
    }

    @Test func pageKeysStayInsideAndNeverOverlap() {
        for item in cases {
            for page in [KeyboardLayout.numbers, .symbols] {
                let geometry = KeyboardGeometry.page(page, letters: item.letters, size: item.size, spacing: item.spacing,
                                                     showsNumberRow: item.number, hidden: item.hidden,
                                                     numberRowGap: item.gap)
                #expect(geometry.keys.count == page.rows.flatMap { $0 }.count - item.hidden.count)
                let bounds = CGRect(origin: .zero, size: item.size).insetBy(dx: -0.01, dy: -0.01)
                for (index, placed) in geometry.keys.enumerated() {
                    #expect(bounds.contains(placed.frame))
                    #expect(placed.frame.width > 4 && placed.frame.height > 4)
                    for other in geometry.keys[(index + 1)...] { #expect(!placed.frame.intersects(other.frame)) }
                }
            }
        }
    }

    @Test func symbolRowKeysAreAsWideAsLetterKeysOnTheNormalLayout() {
        for number in [false, true] {
            let size = CGSize(width: 430, height: 300)
            let letters = KeyboardGeometry(layout: .letters, size: size, spacing: 4, showsNumberRow: number)
            let q = frame(letters, "q").width
            for page in [KeyboardLayout.numbers, .symbols] {
                let geometry = KeyboardGeometry.page(page, letters: .letters, size: size, spacing: 4, showsNumberRow: number)
                let symbolRow = page.rows.count - 2
                for placed in geometry.keys where placed.key.category == .punctuation || placed.key.category == .number {
                    // The numbers page's last symbol row has six keys sharing seven letter widths.
                    let wide = page.page == .numbers && placed.position.row == symbolRow
                    let expected = wide ? (q + 4) * 7 / 6 - 4 : q
                    #expect(abs(placed.frame.width - expected) < 0.001, "\(placed.key.id) on \(page.page)")
                }
                // The #+= or 123 key sits where shift is.
                let switchID = page.page == .numbers ? "page.symbols" : "page.numbers"
                #expect(frame(geometry, switchID) == frame(letters, "shift"))
            }
        }
    }

    @Test func upperRowsShareTheRoomAboveTheLettersPageBottomRows() {
        let size = CGSize(width: 430, height: 300)
        let letters = KeyboardGeometry(layout: .letters, size: size, spacing: 4)
        let numbers = KeyboardGeometry.page(.numbers, letters: .letters, size: size, spacing: 4)
        let rowTop = frame(letters, "z").minY - 2
        let digits = frame(numbers, "1")
        let symbolRow = frame(numbers, "#")
        let punctuation = frame(numbers, "-")
        #expect(abs(digits.minY - 2) < 0.001)
        #expect(abs(frame(numbers, "_").minY - 2 - rowTop) < 0.001)
        #expect(digits.height == symbolRow.height && symbolRow.height == punctuation.height)
        #expect(abs(punctuation.maxY + 2 - rowTop) < 0.001)
        // Three rows share the room of two, and are still comfortably tall.
        #expect(digits.height > 30)
        #expect(digits.height < frame(letters, "q").height)
    }

    @Test func withoutALettersPageOtherPagesLayOutAsBefore() {
        let size = CGSize(width: 430, height: 300)
        let plain = KeyboardGeometry(layout: .numbers, size: size, spacing: 4)
        #expect(plain.keys.count == KeyboardLayout.numbers.rows.flatMap { $0 }.count)
        let heights = Set(plain.keys.map { $0.frame.height })
        #expect(heights.count == 1)
    }

    @Test func numbersAndSymbolsPagesFollowApple() {
        func ids(_ layout: KeyboardLayout, row: Int) -> String { layout.rows[row].map(\.id).joined(separator: " ") }
        #expect(ids(.numbers, row: 0) == "1 2 3 4 5 6 7 8 9 0")
        #expect(ids(.numbers, row: 2) == "- / : ; ( ) $ & @ \"")
        #expect(ids(.numbers, row: 3) == "page.symbols . , ? ! ' _ backspace")
        #expect(ids(.symbols, row: 0) == "[ ] { } # % ^ * + =")
        #expect(ids(.symbols, row: 1) == "_ \\ | ~ < > € £ ¥ •")
        #expect(ids(.symbols, row: 2) == "page.numbers \" . , ? ! ' … backspace")
        for layout in [KeyboardLayout.numbers, .symbols] {
            for row in layout.rows {
                #expect(abs(row.reduce(0) { $0 + $1.width } - 10) < 1e-9)
            }
            let rows = layout.page == .numbers ? Array(layout.rows.dropLast(2)) : Array(layout.rows.dropLast())
            for key in rows.flatMap({ $0 }) where key.category != .action {
                #expect(key.width == 1)
            }
        }
        for key in KeyboardLayout.numbers.rows[3] where key.category != .action {
            #expect(key.width == 7.0 / 6)
        }
    }

    @Test func numbersPageSymbolRowHasNoDuplicatesAndMostUsedSymbols() {
        let all = KeyboardLayout.numbers.rows.flatMap { $0 }.map(\.id)
        #expect(Set(all).count == all.count)
        #expect(KeyboardLayout.numbers.rows[1].map(\.id).joined() == "#%*+=~<>€£")
        #expect(KeyboardLayout.numbers.rows[1].allSatisfy { $0.category == .punctuation })
    }

    /// Themes refer to key ids, so every key that used to be on these pages is still there.
    @Test func everyOldKeyIDIsStillOnItsPage() {
        let oldNumbers = Array("1234567890-/:;()$&@\".,?!'").map(String.init) + ["page.symbols", "backspace"]
        let oldSymbols = Array("[]{}#%^*+=_\\|~<>€£¥•.,?!'").map(String.init) + ["page.numbers", "backspace"]
        let bottom = ["page.letters", "nextKeyboard", "space", "page.tools", "return"]
        let numbers = Set(KeyboardLayout.numbers.rows.flatMap { $0 }.map(\.id))
        let symbols = Set(KeyboardLayout.symbols.rows.flatMap { $0 }.map(\.id))
        #expect(Set(oldNumbers + bottom).isSubset(of: numbers))
        #expect(Set(oldSymbols + bottom).isSubset(of: symbols))
        // A rule written for those ids still picks them out.
        let rule = KeySelector.keys(["$", "page.symbols", "."])
        #expect(rule.keyIDs(in: .numbers).sorted() == ["$", ".", "page.symbols"])
        #expect(KeySelector.category(.number).keyIDs(in: .numbers).count == 10)
    }

    @Test func theNumberRowOfTheLettersPageIsStillTheDigits() {
        let geometry = KeyboardGeometry(layout: .letters, size: CGSize(width: 430, height: 300), spacing: 4, showsNumberRow: true)
        #expect(geometry.keys.filter { $0.position.row == KeyboardGeometry.numberRowIndex }.map(\.key.id).joined() == "1234567890")
    }
}

struct CompactNumbersTests {
    @Test func shortKeyboardsDropTheExtraSymbolRowButKeepEveryOtherKey() {
        // A phone in landscape has letter rows about 29 points tall.
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 29) == .numbersCompact)
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 78) == .numbers)
        // Exactly where three rows in the room of two reach the smallest key height.
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 45) == .numbers)
        #expect(KeyboardLayout.numbersLayout(letterRowHeight: 44.9) == .numbersCompact)
        let compact = KeyboardLayout.numbersCompact.rows.flatMap { $0 }.map(\.id)
        let full = KeyboardLayout.numbers.rows.flatMap { $0 }.map(\.id)
        #expect(Set(compact).isSubset(of: Set(full)))
        #expect(Set(full).subtracting(compact) == Set(KeyboardLayout.numbers.rows[1].map(\.id)))
        #expect(KeyboardLayout.numbersCompact.rows.count == 4)
    }

    @Test func compactPageStillLinesUpWithTheLettersPage() {
        let size = CGSize(width: 430, height: 140)
        let letters = KeyboardGeometry(layout: .letters, size: size, spacing: 4)
        let page = KeyboardGeometry.page(.numbersCompact, letters: .letters, size: size, spacing: 4)
        for id in ["backspace", "space", "return"] {
            #expect(page.keys.first { $0.key.id == id }!.frame == letters.keys.first { $0.key.id == id }!.frame)
        }
        #expect(page.keys.first { $0.key.id == "page.letters" }!.frame == letters.keys.first { $0.key.id == "page.numbers" }!.frame)
    }
}
