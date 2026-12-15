import Foundation
import KeyboardCore

/// Saves a theme as a file and reads one back. A file from outside is never trusted.
enum ThemeFile {
    static let maxBytes = 1_000_000
    static let maxRules = 200
    static let maxNameLength = 60
    static let maxKeysPerRule = 200
    static let formatName = "accessible-keyboard-theme"

    struct Envelope: Codable {
        var format: String
        var version: Int
        var theme: Theme
    }

    enum ImportError: Error, Equatable {
        case tooLarge
        case notAThemeFile

        /// Plain words for the person.
        var message: String {
            switch self {
            case .tooLarge:
                "That file is too big. Theme files are small, under 1 MB. Nothing was imported."
            case .notAThemeFile:
                "That file isn't a theme file from this app, or it is damaged. Nothing was imported."
            }
        }
    }

    struct ImportResult {
        var theme: Theme
        /// Plain notes about anything that was trimmed.
        var notes: [String]
    }

    static func export(_ theme: Theme) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(format: formatName, version: 1, theme: theme))
    }

    /// A safe file name, such as "White on black.json".
    static func fileName(for theme: Theme) -> String {
        let allowed = theme.name.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || scalar == " " || scalar == "-" ? Character(scalar) : "-"
        }
        let base = String(allowed).trimmingCharacters(in: CharacterSet(charactersIn: " -"))
        return (base.isEmpty ? "Theme" : String(base.prefix(60))) + ".json"
    }

    static func importTheme(from data: Data) throws -> ImportResult {
        guard data.count <= maxBytes else { throw ImportError.tooLarge }
        let decoder = JSONDecoder()
        let theme: Theme
        if let envelope = try? decoder.decode(Envelope.self, from: data) {
            guard envelope.format == formatName, envelope.version == 1 else { throw ImportError.notAThemeFile }
            theme = envelope.theme
        } else if let bare = try? decoder.decode(Theme.self, from: data) {
            theme = bare
        } else {
            throw ImportError.notAThemeFile
        }
        return sanitized(theme)
    }

    // MARK: Cleaning

    /// `keepingIDs` is for restoring a backup, where other settings refer to theme ids.
    static func sanitized(_ theme: Theme, keepingIDs: Bool = false) -> ImportResult {
        var notes: [String] = []
        var name = theme.name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines).joined(separator: " ")
        if name.count > maxNameLength {
            name = String(name.prefix(maxNameLength)).trimmingCharacters(in: .whitespaces)
            notes.append("The name was shortened.")
        }
        if name.isEmpty { name = "Imported theme" }
        var rules = theme.rules
        if rules.count > maxRules {
            rules = Array(rules.prefix(maxRules))
            notes.append("Only the first \(maxRules) changes were kept.")
        }
        let result = Theme(
            id: keepingIDs ? theme.id : UUID(), name: name,
            keyboardBackground: opaque(clean(theme.keyboardBackground)),
            base: clean(theme.base),
            rules: rules.map {
                StyleRule(id: keepingIDs ? $0.id : UUID(), selector: clean($0.selector), style: clean($0.style))
            },
            numberRowGap: clamp(theme.numberRowGap, 0...40, fallback: Theme.standardNumberRowGap),
            numberRowDivider: NumberRowDivider(
                isOn: theme.numberRowDivider.isOn, color: theme.numberRowDivider.color.map(clean),
                thickness: clamp(theme.numberRowDivider.thickness, 0...8, fallback: 2)),
            keySpacing: clamp(theme.keySpacing, Theme.keySpacingRange, fallback: Theme.standardKeySpacing),
            bubbleSize: theme.bubbleSize)
        return ImportResult(theme: result, notes: notes)
    }

    static func clamp(_ value: Double, _ range: ClosedRange<Double>, fallback: Double? = nil) -> Double {
        guard value.isFinite else { return fallback ?? range.lowerBound }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    static func clean(_ color: RGBAColor) -> RGBAColor {
        RGBAColor(red: clamp(color.red, 0...1), green: clamp(color.green, 0...1),
                  blue: clamp(color.blue, 0...1), alpha: clamp(color.alpha, 0...1, fallback: 1))
    }

    private static func opaque(_ color: RGBAColor) -> RGBAColor {
        RGBAColor(red: color.red, green: color.green, blue: color.blue)
    }

    static func clean(_ style: ResolvedKeyStyle) -> ResolvedKeyStyle {
        ResolvedKeyStyle(background: clean(style.background), border: clean(style.border),
                         borderWidth: clamp(style.borderWidth, 0...8),
                         text: clean(style.text), fontWeight: style.fontWeight,
                         fontScale: clamp(style.fontScale, 0.5...2, fallback: 1),
                         cornerRadius: clamp(style.cornerRadius, 0...40, fallback: 8),
                         bubbleBackground: style.bubbleBackground.map(clean),
                         bubbleBorder: style.bubbleBorder.map(clean),
                         bubbleText: style.bubbleText.map(clean),
                         bubbleScale: style.bubbleScale.map { clamp($0, 0.5...2, fallback: 1) })
    }

    static func clean(_ style: KeyStyle) -> KeyStyle {
        KeyStyle(background: style.background.map(clean), border: style.border.map(clean),
                 borderWidth: style.borderWidth.map { clamp($0, 0...8) },
                 text: style.text.map(clean), fontWeight: style.fontWeight,
                 fontScale: style.fontScale.map { clamp($0, 0.5...2, fallback: 1) },
                 cornerRadius: style.cornerRadius.map { clamp($0, 0...40, fallback: 8) },
                 bubbleBackground: style.bubbleBackground.map(clean),
                 bubbleBorder: style.bubbleBorder.map(clean),
                 bubbleText: style.bubbleText.map(clean),
                 bubbleScale: style.bubbleScale.map { clamp($0, 0.5...2, fallback: 1) })
    }

    static func clean(_ selector: KeySelector) -> KeySelector {
        switch selector {
        case .row(let row): .row(min(max(row, KeyboardGeometry.numberRowIndex), 20))
        case .column(let column): .column(min(max(column, 0), 20))
        case .keys(let ids):
            .keys(Set(ids.filter { !$0.isEmpty && $0.count <= 20 }.sorted().prefix(maxKeysPerRule)))
        default: selector
        }
    }
}
