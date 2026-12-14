import Foundation

public enum CharacterNames {
    /// What to say for one typed character. Returns the text unchanged when it has no special name.
    public static func spokenName(for text: String) -> String {
        names[text] ?? text
    }

    private static let names: [String: String] = [
        " ": "space", "\n": "new line", ".": "period", ",": "comma", "?": "question mark",
        "!": "exclamation mark", "'": "apostrophe", "\"": "quote", "-": "dash", "/": "slash",
        ":": "colon", ";": "semicolon", "(": "open parenthesis", ")": "close parenthesis",
        "$": "dollar", "&": "ampersand", "@": "at", "[": "open bracket", "]": "close bracket",
        "{": "open brace", "}": "close brace", "#": "hash", "%": "percent", "^": "caret",
        "*": "asterisk", "+": "plus", "=": "equals", "_": "underscore", "\\": "backslash",
        "|": "vertical bar", "~": "tilde", "<": "less than", ">": "greater than",
        "€": "euro", "£": "pound", "¥": "yen", "•": "bullet",
    ]
}
