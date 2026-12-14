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
        "Emoji: open the emoji page and tap your favourites.",
        "Saved text: open the saved text page and tap one.",
        "Arrows and read back: open the tools page. Move the cursor with the arrows and try read back.",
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
