import Testing
@testable import KeyboardCore

struct ContrastTests {
    @Test func parsesHex() {
        #expect(RGBAColor(hex: "#FF0000") == RGBAColor(red: 1, green: 0, blue: 0))
        #expect(RGBAColor(hex: "00ff00") == RGBAColor(red: 0, green: 1, blue: 0))
        #expect(RGBAColor(hex: "#0000FF00") == RGBAColor(red: 0, green: 0, blue: 1, alpha: 0))
        for bad in ["", "#", "#FFF", "GG0000", "#FF00000", "##FF0000", "+F0000", "FF 000", "é00000"] {
            #expect(RGBAColor(hex: bad) == nil, "\(bad)")
        }
    }

    @Test func writesHex() {
        #expect(RGBAColor.white.hexString == "#FFFFFF")
        #expect(RGBAColor(hex: "#1a2b3c")?.hexString == "#1A2B3C")
        #expect(RGBAColor(hex: "#1A2B3C80")?.hexString == "#1A2B3C80")
        #expect(RGBAColor(red: 2, green: -1, blue: 0).hexString == "#FF0000")
    }

    @Test func matchesPublishedContrastValues() {
        #expect(abs(RGBAColor.black.contrastRatio(with: .white) - 21) < 0.001)
        #expect(abs(RGBAColor.white.contrastRatio(with: .black) - 21) < 0.001)
        #expect(abs(RGBAColor.white.contrastRatio(with: .white) - 1) < 0.001)
        #expect(abs(RGBAColor(hex: "#777777")!.contrastRatio(with: .white) - 4.478) < 0.01)
        #expect(abs(RGBAColor(hex: "#FF0000")!.relativeLuminance - 0.2126) < 0.0001)
    }

    @Test func composites() {
        let half = RGBAColor(red: 1, green: 1, blue: 1, alpha: 0.5).composited(over: .black)
        #expect(half == RGBAColor(red: 0.5, green: 0.5, blue: 0.5))
        #expect(RGBAColor(red: 1, green: 0, blue: 0, alpha: 0).composited(over: .white) == .white)
    }

    @Test func picksReadableText() {
        #expect(RGBAColor(hex: "#FFFF00")!.bestTextColor == .black)
        #expect(RGBAColor(hex: "#000080")!.bestTextColor == .white)
    }

    @Test func reportsOnlyLowContrastKeysInLayoutOrder() {
        let base = ResolvedKeyStyle(background: .black, border: .white, borderWidth: 1,
                                    text: .white, fontWeight: .bold)
        var theme = Theme(name: "Test", keyboardBackground: .black, base: base)
        #expect(theme.contrastIssues(in: .letters).isEmpty)
        theme.rules = [StyleRule(selector: .keys(["m", "q"]), style: KeyStyle(text: .black))]
        let issues = theme.contrastIssues(in: .letters)
        #expect(issues.map(\.keyID) == ["q", "m"])
        #expect(abs(issues[0].ratio - 1) < 0.001)
    }

    @Test func clearKeysUseTheKeyboardBackground() {
        let clear = RGBAColor(red: 1, green: 1, blue: 1, alpha: 0)
        let base = ResolvedKeyStyle(background: clear, border: .white, borderWidth: 1,
                                    text: .white, fontWeight: .bold)
        #expect(Theme(name: "Dark", keyboardBackground: .black, base: base)
            .contrastIssues(in: .letters).isEmpty)
        #expect(Theme(name: "Light", keyboardBackground: .white, base: base)
            .contrastIssues(in: .letters).count == KeyboardLayout.letters.rows.flatMap { $0 }.count)
    }
}
