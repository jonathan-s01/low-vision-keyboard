import Foundation
import KeyboardCore

/// A key whose text is hard to read.
struct KeyIssue: Identifiable, Hashable {
    let entry: KeyEntry
    let ratio: Double
    var id: String { "\(entry.page.rawValue)-\(entry.key.id)" }

    /// For keys that are hard to find against the keyboard background.
    var findDescription: String {
        "\(entry.key.spokenName), on the \(entry.page.displayName.lowercased()) page. Best contrast with the keyboard background is \(ContrastWords.rounded(ratio)) to 1"
    }

    var description: String {
        "\(entry.key.spokenName), on the \(entry.page.displayName.lowercased()) page. \(ContrastWords.describe(ratio))"
    }
}

enum ContrastWords {
    static let goal = 7.0

    /// Rounds down, so a key just under the goal never reads as passing.
    static func rounded(_ ratio: Double) -> String {
        String(format: "%.1f", (ratio * 10).rounded(.down) / 10)
    }

    static func verdict(_ ratio: Double) -> String {
        if ratio >= goal { return "easy to read" }
        if ratio >= 4.5 { return "readable, but harder than it needs to be" }
        if ratio >= 3 { return "hard to read" }
        return "very hard to read"
    }

    static func describe(_ ratio: Double) -> String {
        "Contrast \(rounded(ratio)) to 1, \(verdict(ratio))"
    }

    static func symbol(_ ratio: Double) -> String {
        ratio >= goal ? "checkmark.circle" : "exclamationmark.triangle"
    }
}

enum StyleEditing {
    /// Updates the newest rule when it has the same keys, so the newest change always shows.
    /// Otherwise adds a rule at the end.
    static func apply(_ patch: KeyStyle, to selector: KeySelector, in theme: inout Theme) {
        if let last = theme.rules.last, last.selector == selector {
            theme.rules[theme.rules.count - 1].style = merged(last.style, patch)
        } else {
            theme.rules.append(StyleRule(selector: selector, style: patch))
        }
    }

    static func merged(_ base: KeyStyle, _ patch: KeyStyle) -> KeyStyle {
        KeyStyle(background: patch.background ?? base.background,
                 border: patch.border ?? base.border,
                 borderWidth: patch.borderWidth ?? base.borderWidth,
                 text: patch.text ?? base.text,
                 fontWeight: patch.fontWeight ?? base.fontWeight,
                 fontScale: patch.fontScale ?? base.fontScale,
                 cornerRadius: patch.cornerRadius ?? base.cornerRadius,
                 bubbleBackground: patch.bubbleBackground ?? base.bubbleBackground,
                 bubbleBorder: patch.bubbleBorder ?? base.bubbleBorder,
                 bubbleText: patch.bubbleText ?? base.bubbleText,
                 bubbleScale: patch.bubbleScale ?? base.bubbleScale)
    }

    /// The colour a key's label sits on.
    static func fill(of style: ResolvedKeyStyle, in theme: Theme) -> RGBAColor {
        style.background.composited(over: theme.keyboardBackground)
    }

    static func textContrast(_ style: ResolvedKeyStyle, in theme: Theme) -> Double {
        let fill = fill(of: style, in: theme)
        return style.text.composited(over: fill).contrastRatio(with: fill)
    }

    static func ratio(of entry: KeyEntry, in theme: Theme) -> Double {
        textContrast(theme.style(for: entry.key, at: entry.position), in: theme)
    }

    /// Keys on every page whose text is under the goal.
    static func issues(in theme: Theme, context: KeyContext) -> [KeyIssue] {
        KeyCatalog.all(context: context).compactMap { entry in
            guard !KeyCatalog.noContrastCheck.contains(entry.key.id) else { return nil }
            let ratio = ratio(of: entry, in: theme)
            return ratio < ContrastWords.goal ? KeyIssue(entry: entry, ratio: ratio) : nil
        }
    }

    /// Adds rules that set black or white text on the affected keys. A key id can appear on
    /// several pages, so the colour is the one that reads best on all of them.
    static func fixTextColour(in theme: inout Theme, context: KeyContext) {
        let all = KeyCatalog.all(context: context)
        let affected = Set(issues(in: theme, context: context).map(\.entry.key.id))
        var black: Set<String> = []
        var white: Set<String> = []
        for id in affected {
            let fills = all.filter { $0.key.id == id }.map { entry in
                fill(of: theme.style(for: entry.key, at: entry.position), in: theme)
            }
            let blackWorst = fills.map { $0.contrastRatio(with: .black) }.min() ?? 0
            let whiteWorst = fills.map { $0.contrastRatio(with: .white) }.min() ?? 0
            if blackWorst >= whiteWorst { black.insert(id) } else { white.insert(id) }
        }
        if !black.isEmpty { apply(KeyStyle(text: .black), to: .keys(black), in: &theme) }
        if !white.isEmpty { apply(KeyStyle(text: .white), to: .keys(white), in: &theme) }
    }

    /// Keys whose fill and border are both too close to the keyboard background to find easily.
    static func findabilityIssues(in theme: Theme, context: KeyContext, minimum: Double = 3) -> [KeyIssue] {
        KeyCatalog.all(context: context).compactMap { entry in
            guard !KeyCatalog.noFindabilityCheck.contains(entry.key.id) else { return nil }
            let style = theme.style(for: entry.key, at: entry.position)
            let fillRatio = style.background.composited(over: theme.keyboardBackground)
                .contrastRatio(with: theme.keyboardBackground)
            let borderRatio = style.borderWidth > 0
                ? style.border.composited(over: theme.keyboardBackground).contrastRatio(with: theme.keyboardBackground)
                : 1
            let best = max(fillRatio, borderRatio)
            return best < minimum ? KeyIssue(entry: entry, ratio: best) : nil
        }
    }

    /// The theme with text colours fixed, and the keys that still read badly. Black or white
    /// can't reach 7 to 1 on some mid-grey fills.
    static func fixedTextColour(_ theme: Theme, context: KeyContext) -> (theme: Theme, remaining: [KeyIssue]) {
        var fixed = theme
        fixTextColour(in: &fixed, context: context)
        return (fixed, issues(in: fixed, context: context))
    }

    static func summary(of style: KeyStyle) -> String {
        var parts: [String] = []
        if style.background != nil { parts.append("key colour") }
        if style.border != nil { parts.append("border colour") }
        if style.borderWidth != nil { parts.append("border width") }
        if style.text != nil { parts.append("text colour") }
        if style.fontWeight != nil { parts.append("font weight") }
        if style.fontScale != nil { parts.append("label size") }
        if style.cornerRadius != nil { parts.append("corner roundness") }
        if style.bubbleBackground != nil { parts.append("bubble colour") }
        if style.bubbleBorder != nil { parts.append("bubble border colour") }
        if style.bubbleText != nil { parts.append("bubble text colour") }
        if style.bubbleScale != nil { parts.append("bubble size") }
        guard !parts.isEmpty else { return "Changes nothing" }
        let text = parts.joined(separator: ", ")
        return "Sets " + text
    }
}

/// The styles of a group of keys, to show a value or "Mixed".
struct GroupValues {
    let styles: [ResolvedKeyStyle]

    init(selector: KeySelector, theme: Theme, context: KeyContext) {
        styles = KeyCatalog.all(context: context)
            .filter { selector.matches($0.key, at: $0.position) }
            .map { theme.style(for: $0.key, at: $0.position) }
    }

    var isEmpty: Bool { styles.isEmpty }

    /// Nil when the keys differ.
    func common<Value: Equatable>(_ keyPath: KeyPath<ResolvedKeyStyle, Value>) -> Value? {
        guard let first = styles.first?[keyPath: keyPath] else { return nil }
        return styles.allSatisfy { $0[keyPath: keyPath] == first } ? first : nil
    }

    func first<Value>(_ keyPath: KeyPath<ResolvedKeyStyle, Value>) -> Value? {
        styles.first?[keyPath: keyPath]
    }
}
