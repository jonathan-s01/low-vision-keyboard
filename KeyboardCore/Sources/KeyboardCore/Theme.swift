import Foundation

public enum KeyFontWeight: String, Codable, Hashable, Sendable, CaseIterable {
    case regular, medium, semibold, bold, heavy, black
}

/// A partial style. A nil property leaves whatever was set before it.
public struct KeyStyle: Codable, Hashable, Sendable {
    public var background: RGBAColor?
    public var border: RGBAColor?
    public var borderWidth: Double?
    public var text: RGBAColor?
    public var fontWeight: KeyFontWeight?
    /// 1 is the default label size.
    public var fontScale: Double?
    public var cornerRadius: Double?
    /// The popup bubble shown above a pressed key. Nil follows the key's own colours.
    public var bubbleBackground: RGBAColor?
    public var bubbleBorder: RGBAColor?
    public var bubbleText: RGBAColor?
    /// Multiplies the keyboard's bubble size. 1 leaves it as chosen.
    public var bubbleScale: Double?

    public init(background: RGBAColor? = nil, border: RGBAColor? = nil, borderWidth: Double? = nil,
                text: RGBAColor? = nil, fontWeight: KeyFontWeight? = nil, fontScale: Double? = nil,
                cornerRadius: Double? = nil, bubbleBackground: RGBAColor? = nil,
                bubbleBorder: RGBAColor? = nil, bubbleText: RGBAColor? = nil, bubbleScale: Double? = nil) {
        self.background = background
        self.border = border
        self.borderWidth = borderWidth
        self.text = text
        self.fontWeight = fontWeight
        self.fontScale = fontScale
        self.cornerRadius = cornerRadius
        self.bubbleBackground = bubbleBackground
        self.bubbleBorder = bubbleBorder
        self.bubbleText = bubbleText
        self.bubbleScale = bubbleScale
    }
}

/// A complete style, ready to draw.
public struct ResolvedKeyStyle: Codable, Hashable, Sendable {
    public var background: RGBAColor
    public var border: RGBAColor
    public var borderWidth: Double
    public var text: RGBAColor
    public var fontWeight: KeyFontWeight
    public var fontScale: Double
    public var cornerRadius: Double
    /// Nil follows the key. Saved themes from before bubbles existed have none of these.
    public var bubbleBackground: RGBAColor?
    public var bubbleBorder: RGBAColor?
    public var bubbleText: RGBAColor?
    public var bubbleScale: Double?

    public init(background: RGBAColor, border: RGBAColor, borderWidth: Double, text: RGBAColor,
                fontWeight: KeyFontWeight, fontScale: Double = 1, cornerRadius: Double = 8,
                bubbleBackground: RGBAColor? = nil, bubbleBorder: RGBAColor? = nil,
                bubbleText: RGBAColor? = nil, bubbleScale: Double? = nil) {
        self.background = background
        self.border = border
        self.borderWidth = borderWidth
        self.text = text
        self.fontWeight = fontWeight
        self.fontScale = fontScale
        self.cornerRadius = cornerRadius
        self.bubbleBackground = bubbleBackground
        self.bubbleBorder = bubbleBorder
        self.bubbleText = bubbleText
        self.bubbleScale = bubbleScale
    }

    /// What the bubble really uses: its own setting, else the key's.
    public var effectiveBubbleBackground: RGBAColor { bubbleBackground ?? background }
    public var effectiveBubbleBorder: RGBAColor { bubbleBorder ?? border }
    public var effectiveBubbleText: RGBAColor { bubbleText ?? text }
    public var effectiveBubbleScale: Double { bubbleScale ?? 1 }

    public func applying(_ style: KeyStyle) -> ResolvedKeyStyle {
        var result = self
        if let value = style.background { result.background = value }
        if let value = style.border { result.border = value }
        if let value = style.borderWidth { result.borderWidth = value }
        if let value = style.text { result.text = value }
        if let value = style.fontWeight { result.fontWeight = value }
        if let value = style.fontScale { result.fontScale = value }
        if let value = style.cornerRadius { result.cornerRadius = value }
        if let value = style.bubbleBackground { result.bubbleBackground = value }
        if let value = style.bubbleBorder { result.bubbleBorder = value }
        if let value = style.bubbleText { result.bubbleText = value }
        if let value = style.bubbleScale { result.bubbleScale = value }
        return result
    }
}

/// Which keys a style rule applies to.
public enum KeySelector: Codable, Hashable, Sendable {
    case all
    case row(Int)
    case column(Int)
    /// Every other row. `odd: false` starts with the first row.
    case alternatingRows(odd: Bool)
    case alternatingColumns(odd: Bool)
    /// Like a chessboard. `odd: false` includes the top left key.
    case checkerboard(odd: Bool)
    case category(KeyCategory)
    case keys(Set<String>)
    /// The return key while the text field wants an action, such as Go, Search or Send. A style set
    /// for it only shows then, and nothing changes until a rule uses it.
    case actionReturn
}

public struct StyleRule: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var selector: KeySelector
    public var style: KeyStyle

    public init(id: UUID = UUID(), selector: KeySelector, style: KeyStyle) {
        self.id = id
        self.selector = selector
        self.style = style
    }
}

/// A line between the number row and the letters.
public struct NumberRowDivider: Codable, Hashable, Sendable {
    public var isOn = false
    /// Nil follows the keys' text colour.
    public var color: RGBAColor?
    public var thickness = 2.0

    public init(isOn: Bool = false, color: RGBAColor? = nil, thickness: Double = 2) {
        self.isOn = isOn
        self.color = color
        self.thickness = thickness
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isOn = try values.decodeIfPresent(Bool.self, forKey: .isOn) ?? false
        color = try values.decodeIfPresent(RGBAColor.self, forKey: .color)
        thickness = try values.decodeIfPresent(Double.self, forKey: .thickness) ?? 2
    }
}

public struct Theme: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var keyboardBackground: RGBAColor
    public var base: ResolvedKeyStyle
    /// Applied in order, so a later rule wins.
    public var rules: [StyleRule]
    /// Extra space in points between the number row and the letter rows, so they read as separate.
    public var numberRowGap: Double
    /// Lines between rows and between keys. The line under the number row is one of them.
    public var lines: KeyLines
    /// Points between keys, from 0 to 12.
    public var keySpacing: Double
    /// How big the bubble above a pressed key is. Keys can scale it in their own style.
    public var bubbleSize: KeyPopupSize

    public static let standardNumberRowGap = 10.0
    public static let standardKeySpacing = 4.0
    public static let keySpacingRange = 0.0...12.0

    public init(id: UUID = UUID(), name: String, keyboardBackground: RGBAColor,
                base: ResolvedKeyStyle, rules: [StyleRule] = [],
                numberRowGap: Double = Theme.standardNumberRowGap,
                numberRowDivider: NumberRowDivider = NumberRowDivider(), lines: KeyLines? = nil,
                keySpacing: Double = Theme.standardKeySpacing, bubbleSize: KeyPopupSize = .medium) {
        self.id = id
        self.name = name
        self.keyboardBackground = keyboardBackground
        self.base = base
        self.rules = rules
        self.numberRowGap = numberRowGap
        self.lines = lines ?? KeyLines(migrating: numberRowDivider)
        self.keySpacing = keySpacing
        self.bubbleSize = bubbleSize
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, keyboardBackground, base, rules, numberRowGap, numberRowDivider, lines, keySpacing, bubbleSize
    }

    /// Themes saved before the number row gap, key spacing or bubble size existed get the standard ones.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        keyboardBackground = try values.decode(RGBAColor.self, forKey: .keyboardBackground)
        base = try values.decode(ResolvedKeyStyle.self, forKey: .base)
        rules = try values.decode([StyleRule].self, forKey: .rules)
        numberRowGap = try values.decodeIfPresent(Double.self, forKey: .numberRowGap) ?? Theme.standardNumberRowGap
        if let saved = try values.decodeIfPresent(KeyLines.self, forKey: .lines) {
            lines = saved
        } else {
            lines = KeyLines(migrating: try values.decodeIfPresent(NumberRowDivider.self, forKey: .numberRowDivider)
                ?? NumberRowDivider())
        }
        keySpacing = try values.decodeIfPresent(Double.self, forKey: .keySpacing) ?? Theme.standardKeySpacing
        bubbleSize = try values.decodeIfPresent(KeyPopupSize.self, forKey: .bubbleSize) ?? .medium
    }

    /// Written so that older versions of the app still show the number row line.
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(name, forKey: .name)
        try values.encode(keyboardBackground, forKey: .keyboardBackground)
        try values.encode(base, forKey: .base)
        try values.encode(rules, forKey: .rules)
        try values.encode(numberRowGap, forKey: .numberRowGap)
        try values.encode(numberRowDivider, forKey: .numberRowDivider)
        try values.encode(lines, forKey: .lines)
        try values.encode(keySpacing, forKey: .keySpacing)
        try values.encode(bubbleSize, forKey: .bubbleSize)
    }

    /// The number row line as older versions of the app saw it.
    public var numberRowDivider: NumberRowDivider {
        NumberRowDivider(isOn: lines.coversNumberRowGap, color: lines.color, thickness: lines.thickness)
    }

    /// The spacing the layout uses: the chosen one, widened when the lines need more room.
    public var effectiveKeySpacing: Double {
        lines.requiredSpacing.map { max(keySpacing, $0) } ?? keySpacing
    }

    public func style(for key: Key, at position: KeyPosition) -> ResolvedKeyStyle {
        if let part = EmojiPart(keyID: key.id) { return style(forEmojiPart: part) }
        return rules.reduce(base) { style, rule in
            rule.selector.matches(key, at: position) ? style.applying(rule.style) : style
        }
    }
}
