import Foundation

extension RGBAColor {
    /// Accepts "RRGGBB" or "RRGGBBAA", with or without a leading "#". Returns nil for anything else.
    public init?(hex: String) {
        fatalError("not implemented")
    }

    /// "#RRGGBB" in capitals, or "#RRGGBBAA" when alpha is below 1.
    public var hexString: String {
        fatalError("not implemented")
    }

    /// This colour drawn on top of an opaque background. The result is opaque.
    public func composited(over background: RGBAColor) -> RGBAColor {
        fatalError("not implemented")
    }

    /// WCAG 2.2 relative luminance. Ignores alpha.
    public var relativeLuminance: Double {
        fatalError("not implemented")
    }

    /// WCAG 2.2 contrast ratio from 1 to 21. Ignores alpha.
    public func contrastRatio(with other: RGBAColor) -> Double {
        fatalError("not implemented")
    }

    /// Black or white, whichever has the higher contrast with this colour.
    public var bestTextColor: RGBAColor {
        fatalError("not implemented")
    }
}

public struct ContrastIssue: Hashable, Sendable {
    public let keyID: String
    public let ratio: Double
}

extension Theme {
    /// Keys whose text contrast with their own background is below `minimum`, in layout order.
    /// Composites a translucent key background over the keyboard background first, and then
    /// translucent text over that result.
    public func contrastIssues(in layout: KeyboardLayout, minimum: Double = 7) -> [ContrastIssue] {
        fatalError("not implemented")
    }
}
