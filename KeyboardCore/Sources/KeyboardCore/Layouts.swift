import Foundation

extension KeyboardLayout {
    public static let letters = KeyboardLayout(page: .letters, rows: [
        "qwertyuiop".map(letter),
        "asdfghjkl".map(letter),
        [shift] + "zxcvbnm".map(letter) + [backspace],
        bottomRow(switchTo: .numbers, label: "123", spoken: "numbers"),
    ])

    public static let wideLetters = KeyboardLayout(page: .letters, rows: [
        "abcdef".map(letter),
        "ghijkl".map(letter),
        "mnopqr".map(letter),
        "stuvwx".map(letter),
        [shift] + "yz".map(letter) + ",.".map(symbol) + [backspace],
        bottomRow(switchTo: .numbers, label: "123", spoken: "numbers"),
    ])

    /// Apple's numbers page, with a row of common symbols under the digits. The bottom symbol row has
    /// six keys, so each is wider than a letter key and easier to hit. The ellipsis is on the symbols page.
    public static let numbers = KeyboardLayout(page: .numbers, rows: [
        "1234567890".map(symbol),
        "#%*+=~<>€£".map(symbol),
        "-/:;()$&@\"".map(symbol),
        [pageKey(.symbols, label: "#+=", spoken: "more symbols", width: 1.5)]
            + ".,?!'_".map(lastRowSymbol) + [backspace],
        bottomRow(switchTo: .letters, label: "ABC", spoken: "letters"),
    ])

    /// The numbers page without the extra symbol row, for keyboards too short to give five rows keys
    /// big enough to hit. The keys keep their ids, so themes treat them the same.
    public static let numbersCompact = KeyboardLayout(page: .numbers, rows: [numbers.rows[0], numbers.rows[2],
                                                                            numbers.rows[3], numbers.rows[4]])

    /// The smallest height a key on the numbers page may get before the extra symbol row is dropped.
    public static let smallestNumbersKeyHeight = 30.0

    /// The numbers page that fits. The pages above the letters page's last two rows share the room of
    /// two letter rows, so three rows of keys there are each two thirds of a letter row tall.
    public static func numbersLayout(letterRowHeight: Double) -> KeyboardLayout {
        letterRowHeight * 2 / 3 >= smallestNumbersKeyHeight ? numbers : numbersCompact
    }

    /// The same for any arrangement. The custom numbers page is used as it is, however short the
    /// keyboard: dropping a row would drop keys the person chose, and they can see and fix the page.
    public static func numbersLayout(letterRowHeight: Double, arrangement: LetterArrangement,
                                     custom: CustomLayouts) -> KeyboardLayout {
        arrangement == .custom ? custom.layout(for: .numbers) ?? numbers
            : numbersLayout(letterRowHeight: letterRowHeight)
    }

    public static let symbols = KeyboardLayout(page: .symbols, rows: [
        "[]{}#%^*+=".map(symbol),
        "_\\|~<>€£¥•".map(symbol),
        [pageKey(.numbers, label: "123", spoken: "numbers", width: 1.5)]
            + "\".,?!'…".map(symbol) + [backspace],
        bottomRow(switchTo: .letters, label: "ABC", spoken: "letters"),
    ])

    /// The saved text and tools pages (and the old in-keyboard emoji page) draw their own grids, so they have no layout here.
    public static func layout(for page: KeyboardPage,
                              arrangement: LetterArrangement = .qwerty,
                              custom: CustomLayouts = CustomLayouts()) -> KeyboardLayout? {
        if arrangement == .custom, let chosen = custom.layout(for: page) { return chosen }
        return switch page {
        case .letters: arrangement == .wide ? wideLetters : letters
        case .numbers: numbers
        case .symbols: symbols
        case .emoji, .savedText, .tools: nil
        }
    }

    private static let shift = Key(id: "shift", label: "⇧", spokenName: "shift",
                                   action: .shift, category: .action, width: 1.5)
    private static let backspace = Key(id: "backspace", label: "⌫", spokenName: "delete",
                                       action: .backspace, category: .action, width: 1.5)

    private static func letter(_ character: Character) -> Key {
        let text = String(character)
        return Key(id: text, label: text, spokenName: text, action: .character(text),
                   category: "aeiou".contains(character) ? .vowel : .consonant)
    }

    /// The numbers page's last symbol row has six keys sharing the room of seven.
    private static func lastRowSymbol(_ character: Character) -> Key {
        symbol(character, width: 7.0 / 6)
    }

    private static func symbol(_ character: Character) -> Key {
        symbol(character, width: 1)
    }

    private static func symbol(_ character: Character, width: Double) -> Key {
        let text = String(character)
        return Key(id: text, label: text, spokenName: CharacterNames.spokenName(for: text),
                   action: .character(text),
                   category: character.isNumber ? .number : .punctuation, width: width)
    }

    private static func pageKey(_ page: KeyboardPage, label: String, spoken: String,
                                width: Double) -> Key {
        Key(id: "page.\(page.rawValue)", label: label, spokenName: spoken,
            action: .page(page), category: .action, width: width)
    }

    /// The More key shows four arrows pointing out. KeyGridView draws the SF Symbol
    /// `arrow.up.and.down.and.arrow.left.and.right` for it and falls back to this character.
    public static let moreLabel = "✥"
    public static let moreSymbolName = "arrow.up.and.down.and.arrow.left.and.right"

    /// 123 or ABC, the globe when iOS asks for one, space, More and return. Emoji has its own keyboard,
    /// so there is no emoji key and its width went to the space bar.
    /// The globe is hidden by the keyboard unless `needsInputModeSwitchKey` is true, and its width
    /// then goes to the space bar. Return is as wide as the 123 key.
    private static func bottomRow(switchTo page: KeyboardPage, label: String,
                                  spoken: String) -> [Key] {
        [
            pageKey(page, label: label, spoken: spoken, width: 1.5),
            Key(id: "nextKeyboard", label: "🌐", spokenName: "next keyboard",
                action: .nextKeyboard, category: .action, width: 1.25),
            Key(id: "space", label: "space", spokenName: "space", action: .space,
                category: .space, width: 4.5),
            pageKey(.tools, label: moreLabel, spoken: "more", width: 1.25),
            Key(id: "return", label: "⏎", spokenName: "return", action: .returnKey,
                category: .action, width: 1.5),
        ]
    }
}
