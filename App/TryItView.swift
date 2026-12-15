import SwiftUI

struct TryItView: View {
    @State private var big = ""
    @State private var search = ""
    @State private var email = ""
    @State private var web = ""
    @State private var longText = ""

    private let checks = [
        "Tapping: tap some letters. Each one should type when you lift your finger.",
        "Swiping: slide through the letters of a word, then lift. Check the word and the other choices.",
        "Deleting: delete one letter, then hold delete. Delete straight after a swipe.",
        "Autocorrect: type a word with a mistake, then press space. Delete straight after to get back what you typed.",
        "Bubble: press a letter. A bubble should appear above it, also for the far left and right keys (Q, P, A, L). Try each bubble size in Typing, including Huge.",
        "Number row: turn on the extra row of numbers. It should sit apart from the letters. Try the gap and the line in the theme editor.",
        "Bottom row: check 123, emoji, space, More and return. The return key shows a symbol. The globe appears only when iOS asks for it.",
        "Emoji: open the emoji page and tap your favourites.",
        "More page: tap More. Move the cursor with the large arrows, including up and down in text with several lines. Try the Saved text button and read back.",
        "Speak last word: type a word, then hold More until you hear it. Letting go should not open the page. With VoiceOver, use the Speak last word action on More.",
        "VoiceOver keys: with VoiceOver on, touch M, then L and P. Each should read its own letter. Check the number row and the bottom row can be reached.",
        "Direct touch: turn on Direct touch with VoiceOver in Speech. With VoiceOver on, type and swipe as usual. Touch the keyboard, slide to hear keys and lift to type. If keys still read aloud and need double taps, turn on Direct Touch in the VoiceOver rotor. Alternative without the setting: Settings, Accessibility, VoiceOver, Typing, Typing Style: Touch Typing.",
        "Theme switching: change theme from the tools page and check that the colours change.",
        "Dictation: look for Apple's microphone button. It may be missing on some devices.",
    ]

    var body: some View {
        Form {
            Section {
                Text("Tap a box, then switch to this keyboard with the globe key. Nothing you type here is saved.")
                Button("Clear all fields") {
                    big = ""; search = ""; email = ""; web = ""; longText = ""
                }
                .frame(minHeight: 44)
            }
            Section {
                ForEach(checks, id: \.self) { Text($0) }
            } header: {
                Text("Things to check")
            }
            field("Large text", clear: { big = "" }, isEmpty: big.isEmpty) {
                TextField("Type here", text: $big, axis: .vertical)
                    .font(.largeTitle)
            }
            field("Search", clear: { search = "" }, isEmpty: search.isEmpty) {
                TextField("Search for something", text: $search)
                    .submitLabel(.search)
            }
            field("Email address", clear: { email = "" }, isEmpty: email.isEmpty) {
                TextField("name@example.com", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            field("Web address", clear: { web = "" }, isEmpty: web.isEmpty) {
                TextField("example.com", text: $web)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            field("Several lines", clear: { longText = "" }, isEmpty: longText.isEmpty) {
                TextField("Write a few lines", text: $longText, axis: .vertical)
                    .lineLimit(4...)
            }
        }
        .navigationTitle("Try it")
    }

    private func field<Content: View>(_ title: String, clear: @escaping () -> Void, isEmpty: Bool,
                                      @ViewBuilder content: () -> Content) -> some View {
        Section {
            content()
                .frame(minHeight: 44, alignment: .topLeading)
                .accessibilityLabel(title)
            if !isEmpty {
                Button("Clear", action: clear).frame(minHeight: 44)
            }
        } header: {
            Text(title)
        }
    }
}
