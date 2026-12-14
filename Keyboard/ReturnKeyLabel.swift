import UIKit

enum ReturnKeyLabel {
    /// Nil keeps the layout's own "return".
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
