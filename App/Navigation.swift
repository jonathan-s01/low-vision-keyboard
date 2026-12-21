import Observation
import SwiftUI

enum Destination: Hashable {
    case themes
    case themeEditor(UUID)
    case typing
    case customLayout
    case swipePractice
    case personalCorrections
    case myWords
    case speech
    case favouriteEmoji
    case savedText
    case savedTextItem(UUID)
    case tryIt
    case setup
    case backup
    case about
    case licence(String)
}

/// Holds the navigation path so buttons inside rows can open screens.
@MainActor
@Observable
final class Navigator {
    var path: [Destination] = []
}

struct DestinationView: View {
    let destination: Destination

    var body: some View {
        switch destination {
        case .themes: ThemesView()
        case .themeEditor(let id): ThemeEditorView(themeID: id)
        case .typing: TypingView()
        case .customLayout: CustomLayoutView()
        case .swipePractice: SwipePracticeView()
        case .personalCorrections: PersonalCorrectionsView()
        case .myWords: MyWordsView()
        case .speech: SpeechView()
        case .favouriteEmoji: FavouriteEmojiView()
        case .savedText: SavedTextView()
        case .savedTextItem(let id): SavedTextEditView(itemID: id)
        case .tryIt: TryItView()
        case .setup: SetupView()
        case .backup: BackupView()
        case .about: AboutView()
        case .licence(let id): LicenceView(id: id)
        }
    }
}
