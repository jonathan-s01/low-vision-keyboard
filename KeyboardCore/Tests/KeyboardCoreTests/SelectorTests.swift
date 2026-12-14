import Testing
@testable import KeyboardCore

struct SelectorTests {
    let layout = KeyboardLayout.letters

    @Test func rowsAndColumns() {
        #expect(KeySelector.all.keyIDs(in: layout).count == layout.rows.flatMap { $0 }.count)
        #expect(KeySelector.row(0).keyIDs(in: layout).joined() == "qwertyuiop")
        #expect(KeySelector.column(0).keyIDs(in: layout) == ["q", "a", "shift", "page.numbers"])
        #expect(KeySelector.row(9).keyIDs(in: layout).isEmpty)
    }

    @Test func alternating() {
        #expect(KeySelector.alternatingRows(odd: false).keyIDs(in: layout).prefix(11).joined() == "qwertyuiopshift")
        #expect(KeySelector.alternatingRows(odd: true).keyIDs(in: layout).first == "a")
        #expect(KeySelector.alternatingColumns(odd: false).keyIDs(in: layout).prefix(5).joined() == "qetuo")
        #expect(KeySelector.checkerboard(odd: false).keyIDs(in: layout).prefix(6).joined() == "qetuos")
        #expect(KeySelector.checkerboard(odd: true).keyIDs(in: layout).prefix(6).joined() == "wryipa")
    }

    @Test func categoriesAndChosenKeys() {
        #expect(KeySelector.category(.vowel).keyIDs(in: layout).joined() == "euioa")
        #expect(KeySelector.keys(["z", "q", "missing"]).keyIDs(in: layout) == ["q", "z"])
    }

    @Test func titles() {
        #expect(KeySelector.all.title == "All keys")
        #expect(KeySelector.row(0).title == "Row 1")
        #expect(KeySelector.column(2).title == "Column 3")
        #expect(KeySelector.alternatingRows(odd: false).title == "Alternating rows, starting with row 1")
        #expect(KeySelector.alternatingColumns(odd: true).title == "Alternating columns, starting with column 2")
        #expect(KeySelector.checkerboard(odd: false).title == "Checkerboard A")
        #expect(KeySelector.checkerboard(odd: true).title == "Checkerboard B")
        #expect(KeySelector.category(.vowel).title == "Vowels")
        #expect(KeySelector.category(.action).title == "Action keys")
        #expect(KeySelector.category(.space).title == "Space bar")
        #expect(KeySelector.category(.punctuation).title == "Punctuation")
        #expect(KeySelector.keys(["a"]).title == "1 chosen key")
        #expect(KeySelector.keys(["a", "b"]).title == "2 chosen keys")
    }

    @Test func laterRulesWin() {
        let base = ResolvedKeyStyle(background: .black, border: .white, borderWidth: 1,
                                    text: .white, fontWeight: .regular)
        let theme = Theme(name: "Test", keyboardBackground: .black, base: base, rules: [
            StyleRule(selector: .row(0), style: KeyStyle(background: .white, fontWeight: .black)),
            StyleRule(selector: .keys(["q"]), style: KeyStyle(background: .black)),
        ])
        let q = layout.rows[0][0]
        let style = theme.style(for: q, at: KeyPosition(row: 0, column: 0))
        #expect(style.background == .black)
        #expect(style.fontWeight == .black)
    }
}
