import UIKit

enum ReturnKeyLabel {
    /// What VoiceOver and speech call the return key: "Send", "Go", "Return" and so on.
    static func spokenName(for type: UIReturnKeyType?) -> String {
        label(for: type)?.capitalized ?? "Return"
    }

    /// The short word the key shows when the field wants an action, such as "Done". Nil for a plain return.
    static func title(for type: UIReturnKeyType?) -> String? {
        label(for: type)?.capitalized
    }

    /// Nil when the field just wants a plain return.
    static func label(for type: UIReturnKeyType?) -> String? {
        switch type {
        case .go: "go"
        case .google, .search, .yahoo: "search"
        case .join: "join"
        case .next: "next"
        case .route: "route"
        case .send: "send"
        case .done: "done"
        case .emergencyCall: "call"
        case .continue: "continue"
        default: nil
        }
    }
}
