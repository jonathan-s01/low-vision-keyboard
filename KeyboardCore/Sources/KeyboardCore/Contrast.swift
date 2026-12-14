import Foundation

extension RGBAColor {
    /// Accepts "RRGGBB" or "RRGGBBAA", with or without a leading "#". Returns nil for anything else.
    public init?(hex: String) {
        var hex = hex
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6 || hex.count == 8 else { return nil }
        let digits = hex.compactMap { $0.isASCII ? $0.hexDigitValue : nil }
        guard digits.count == hex.count else { return nil }
        let components = stride(from: 0, to: digits.count, by: 2).map {
            Double(digits[$0] * 16 + digits[$0 + 1]) / 255
        }
        if components.count == 4 {
            self.init(red: components[0], green: components[1], blue: components[2], alpha: components[3])
        } else {
            self.init(red: components[0], green: components[1], blue: components[2])
        }
    }

    /// "#RRGGBB" in capitals, or "#RRGGBBAA" when alpha is below 1.
    public var hexString: String {
        func byte(_ value: Double) -> Int {
            Int((min(max(value, 0), 1) * 255).rounded())
        }
        let r = byte(red), g = byte(green), b = byte(blue), a = byte(alpha)
        var result = String(format: "#%02X%02X%02X", r, g, b)
        if a < 255 {
            result += String(format: "%02X", a)
        }
        return result
    }

    /// This colour drawn on top of an opaque background. The result is opaque.
    public func composited(over background: RGBAColor) -> RGBAColor {
        func blend(_ top: Double, _ bottom: Double) -> Double {
            top * alpha + bottom * (1 - alpha)
        }
        return RGBAColor(red: blend(red, background.red),
                         green: blend(green, background.green),
                         blue: blend(blue, background.blue),
                         alpha: 1)
    }

    /// WCAG 2.2 relative luminance. Ignores alpha.
    public var relativeLuminance: Double {
        func linearize(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
    }

    /// WCAG 2.2 contrast ratio from 1 to 21. Ignores alpha.
    public func contrastRatio(with other: RGBAColor) -> Double {
        let lighter = max(relativeLuminance, other.relativeLuminance)
        let darker = min(relativeLuminance, other.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Black or white, whichever has the higher contrast with this colour.
    public var bestTextColor: RGBAColor {
        contrastRatio(with: .black) >= contrastRatio(with: .white) ? .black : .white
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
        var issues: [ContrastIssue] = []
        for (row, keys) in layout.rows.enumerated() {
            for (column, key) in keys.enumerated() {
                let style = style(for: key, at: KeyPosition(row: row, column: column))
                let background = style.background.composited(over: keyboardBackground)
                let text = style.text.composited(over: background)
                let ratio = text.contrastRatio(with: background)
                if ratio < minimum {
                    issues.append(ContrastIssue(keyID: key.id, ratio: ratio))
                }
            }
        }
        return issues
    }
}
