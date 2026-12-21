import KeyboardCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
        @Bindable var navigator = navigator
        NavigationStack(path: $navigator.path) {
            List {
                NoticesSection()
                Section("Look") {
                    row(.themes, "paintpalette", "Themes", "In use: \(model.settings.activeTheme.name)")
                    row(.sizeAndLayout, "arrow.up.left.and.arrow.down.right", "Size and layout",
                        "Letter layout, height, bubble and number row")
                }
                Section("Typing") {
                    row(.swipeTyping, "scribble.variable", "Swipe typing",
                        model.settings.typing.allowsSwipe ? "On" : "Off")
                    row(.touchAndHold, "hand.tap", "Touch and hold", "Touch, delete, More and 123 keys")
                    row(.spelling, "textformat.abc", "Spelling and capitals", "Autocorrect, my words, contact names and typo fixes")
                    row(.savedText, "text.quote", "Saved text", savedSummary)
                }
                Section("Sound and speech") {
                    row(.whatItSays, "text.bubble", "What it says", "Which letters, words and keys are said")
                    row(.voice, "waveform", "Voice", "Voice, speed and volume")
                    row(.voiceOver, "accessibility", "VoiceOver", "Direct touch and speaking")
                    row(.soundsAndVibration, "speaker.wave.2", "Sounds and vibration", "Key clicks and buzzes")
                }
                Section("Emoji") {
                    row(.favouriteEmoji, "face.smiling", "Favourite emoji",
                        "\(model.settings.favoriteEmoji.emoji.count) of \(FavoriteEmoji.capacity) chosen")
                    row(.emojiKeyboard, "keyboard", "Emoji keyboard", "Emoji size and keyboard height")
                }
                Section("Help") {
                    row(.setup, "gearshape", "Setup", "Turn the keyboard on")
                    row(.tryIt, "pencil.line", "Try it", "Type in a few kinds of field")
                    row(.backup, "externaldrive", "Backup and restore", "Save or restore all your settings")
                    row(.about, "info.circle", "About", "Privacy and credits")
                }
            }
            .navigationTitle("Accessible Keyboard")
            .navigationDestination(for: Destination.self) { DestinationView(destination: $0) }
        }
    }

    private var savedSummary: String {
        let count = model.settings.savedText.count
        return count == 1 ? "1 saved" : "\(count) saved"
    }

    private func row(_ destination: Destination, _ symbol: String, _ title: String, _ detail: String) -> some View {
        NavigationLink(value: destination) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .frame(minWidth: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 44)
        }
    }
}


/// Plain messages about saving settings.
struct NoticesSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.usesFallbackStorage || model.recoveryNotice != nil || model.saveFailed {
            Section {
                if model.usesFallbackStorage {
                    NoticeRow(systemImage: "exclamationmark.triangle",
                              title: "The keyboard can't see your settings",
                              text: "In this build, the app can't share settings with the keyboard. Your changes are saved in the app only.")
                }
                if let notice = model.recoveryNotice {
                    NoticeRow(systemImage: "doc.badge.ellipsis", title: "Settings were reset", text: notice)
                    Button("Dismiss this message") { model.recoveryNotice = nil }
                        .frame(minHeight: 44)
                }
                if model.saveFailed {
                    NoticeRow(systemImage: "xmark.octagon", title: "Settings were not saved",
                              text: "The app could not write your settings. Your latest changes may be lost when you close the app.")
                }
            }
        }
    }
}
