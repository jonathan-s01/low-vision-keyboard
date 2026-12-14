import Foundation

extension Theme {
    /// Fixed ids keep the chosen theme stable across launches.
    public static let starters: [Theme] = [
        make(1, "White on black", background: 0x000000, key: 0x000000, text: 0xFFFFFF, border: 0xFFFFFF),
        make(2, "Yellow on black", background: 0x000000, key: 0x000000, text: 0xFFFF00, border: 0xFFFF00),
        make(3, "Black on white", background: 0xFFFFFF, key: 0xFFFFFF, text: 0x000000, border: 0x000000),
        make(4, "Black on cream", background: 0xE8DCC0, key: 0xFFF8E7, text: 0x000000, border: 0x000000),
        make(5, "Alternating columns", background: 0x000000, key: 0x000000, text: 0xFFFFFF,
             border: 0xFFFFFF, rules: [
                StyleRule(id: id(501), selector: .alternatingColumns(odd: true),
                          style: KeyStyle(background: rgb(0x002B5C), border: rgb(0xFFFF00),
                                          text: rgb(0xFFFF00))),
             ]),
    ]

    private static func make(_ number: Int, _ name: String, background: Int, key: Int, text: Int,
                             border: Int, rules: [StyleRule] = []) -> Theme {
        Theme(id: id(number), name: name, keyboardBackground: rgb(background),
              base: ResolvedKeyStyle(background: rgb(key), border: rgb(border), borderWidth: 2,
                                     text: rgb(text), fontWeight: .bold),
              rules: rules)
    }

    private static func id(_ number: Int) -> UUID {
        UUID(uuidString: "00000000-0000-4000-8000-" + String(format: "%012d", number))!
    }

    private static func rgb(_ value: Int) -> RGBAColor {
        RGBAColor(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}
