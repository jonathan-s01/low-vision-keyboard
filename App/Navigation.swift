import Observation
import SwiftUI

enum Destination: Hashable {
    case themes
    case themePage(UUID)
    case themeEditor(UUID)
    case themeChanges(UUID)
    case sizeAndLayout
    case customLayout
    case swipeTyping
    case swipePractice
    case tapPractice
    case touchAndHold
    case spelling
    case wordSuggestions
    case myWords
    case personalCorrections
    case savedText
    case savedTextItem(UUID)
    case whatItSays
    case voice
    case voiceOver
    case soundsAndVibration
    case favouriteEmoji
    case emojiKeyboard
    case setup
    case tryIt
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
    @Environment(AppModel.self) private var model
    let destination: Destination

    var body: some View {
        page
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if model.saveFailed { SaveFailureBannerView() }
            }
    }

    @ViewBuilder
    private var page: some View {
        switch destination {
        case .themes: ThemesView()
        case .themePage(let id): ThemePageView(themeID: id)
        case .themeEditor(let id): ThemeEditorView(themeID: id)
        case .themeChanges(let id): ThemeChangesView(themeID: id)
        case .sizeAndLayout: SizeAndLayoutView()
        case .customLayout: CustomLayoutView()
        case .swipeTyping: SwipeTypingView()
        case .swipePractice: SwipePracticeView()
        case .tapPractice: TapPracticeView()
        case .touchAndHold: TouchAndHoldView()
        case .spelling: SpellingView()
        case .wordSuggestions: SuggestionsView()
        case .myWords: MyWordsView()
        case .personalCorrections: PersonalCorrectionsView()
        case .savedText: SavedTextView()
        case .savedTextItem(let id): SavedTextEditView(itemID: id)
        case .whatItSays: WhatItSaysView()
        case .voice: VoiceView()
        case .voiceOver: VoiceOverSettingsView()
        case .soundsAndVibration: SoundsAndVibrationView()
        case .favouriteEmoji: FavouriteEmojiView()
        case .emojiKeyboard: EmojiKeyboardSettingsView()
        case .setup: SetupView()
        case .tryIt: TryItView()
        case .backup: BackupView()
        case .about: AboutView()
        case .licence(let id): LicenceView(id: id)
        }
    }
}
