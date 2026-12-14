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

    public init(background: RGBAColor? = nil, border: RGBAColor? = nil, borderWidth: Double? = nil,
                text: RGBAColor? = nil, fontWeight: KeyFontWeight? = nil, fontScale: Double? = nil,
                cornerRadius: Double? = nil) {
        self.background = background
        self.border = border
        self.borderWidth = borderWidth
        self.text = text
        self.fontWeight = fontWeight
        self.fontScale = fontScale
        self.cornerRadius = cornerRadius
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

    public init(background: RGBAColor, border: RGBAColor, borderWidth: Double, text: RGBAColor,
                fontWeight: KeyFontWeight, fontScale: Double = 1, cornerRadius: Double = 8) {
        self.background = background
        self.border = border
        self.borderWidth = borderWidth
        self.text = text
        self.fontWeight = fontWeight
        self.fontScale = fontScale
        self.cornerRadius = cornerRadius
    }

    public func applying(_ style: KeyStyle) -> ResolvedKeyStyle {
        var result = self
        if let value = style.background { result.background = value }
        if let value = style.border { result.border = value }
        if let value = style.borderWidth { result.borderWidth = value }
        if let value = style.text { result.text = value }
        if let value = style.fontWeight { result.fontWeight = value }
        if let value = style.fontScale { result.fontScale = value }
        if let value = style.cornerRadius { result.cornerRadius = value }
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

public struct Theme: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var keyboardBackground: RGBAColor
    public var base: ResolvedKeyStyle
    /// Applied in order, so a later rule wins.
    public var rules: [StyleRule]

    public init(id: UUID = UUID(), name: String, keyboardBackground: RGBAColor,
                base: ResolvedKeyStyle, rules: [StyleRule] = []) {
        self.id = id
        self.name = name
        self.keyboardBackground = keyboardBackground
        self.base = base
        self.rules = rules
    }

    public func style(for key: Key, at position: KeyPosition) -> ResolvedKeyStyle {
        rules.reduce(base) { style, rule in
            rule.selector.matches(key, at: position) ? style.applying(rule.style) : style
        }
    }
}
