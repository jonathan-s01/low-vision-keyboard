import AudioToolbox
import KeyboardCore
import UIKit

enum FeedbackKind: Equatable {
    case letter, space, delete, returnKey, shift, other
    /// The cursor or delete ran into the start or end of the text.
    case end

    init(_ action: KeyAction) {
        switch action {
        case .character: self = .letter
        case .space: self = .space
        case .backspace: self = .delete
        case .returnKey: self = .returnKey
        case .shift: self = .shift
        default: self = .other
        }
    }
}

/// Click sounds and vibration. Both need Full Access, so they stay off without it.
@MainActor
final class FeedbackController {
    var playsSounds = false
    var vibrates = false
    var hasFullAccess = false

    private var generators: [FeedbackKind: UIImpactFeedbackGenerator] = [:]

    func play(_ kind: FeedbackKind) {
        guard hasFullAccess else { return }
        if kind == .end {
            // A different, longer pattern than a key press, so the edge is felt even when keys repeat fast.
            if vibrates {
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.warning)
            }
            return
        }
        if playsSounds { AudioServicesPlaySystemSound(Self.sound(for: kind)) }
        if vibrates {
            let generator = generators[kind] ?? UIImpactFeedbackGenerator(style: Self.style(for: kind))
            generators[kind] = generator
            generator.impactOccurred()
        }
    }

    private static func sound(for kind: FeedbackKind) -> SystemSoundID {
        switch kind {
        case .letter, .other, .end: 1104
        case .space: 1105
        case .delete: 1155
        case .shift: 1156
        case .returnKey: 1103
        }
    }

    private static func style(for kind: FeedbackKind) -> UIImpactFeedbackGenerator.FeedbackStyle {
        switch kind {
        case .letter, .other: .light
        case .space: .soft
        case .delete: .rigid
        case .shift: .medium
        case .returnKey, .end: .heavy
        }
    }
}
