import AudioToolbox
import KeyboardCore
import UIKit

enum FeedbackKind: Equatable {
    case letter, space, delete, returnKey, shift, other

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
        if playsSounds { AudioServicesPlaySystemSound(Self.sound(for: kind)) }
        if vibrates {
            let generator = generators[kind] ?? UIImpactFeedbackGenerator(style: Self.style(for: kind))
            generators[kind] = generator
            generator.impactOccurred()
        }
    }

    private static func sound(for kind: FeedbackKind) -> SystemSoundID {
        switch kind {
        case .letter, .other: 1104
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
        case .returnKey: .heavy
        }
    }
}
