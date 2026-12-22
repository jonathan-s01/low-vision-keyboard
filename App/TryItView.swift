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
        "Swipe practice: in Typing, Swipe typing, open Swipe practice and swipe the words shown. The keyboard drawn there should be the same size and in the same place as the real one. Put a second finger down, or zoom: that swipe must not count. With VoiceOver, the area reads as one swipe area and each word is announced. Stop and see the result, check the words and the toggle, then delete the practice swipes: the correction should go back to zero.",
        "Tap practice: in Typing, Touch and hold, open Tap practice. A key is shown large and said aloud, and the keyboard below shows the page it is on (letters, numbers or symbols, drawn like the real one). Tap it as you normally do. A second finger, a Zoom gesture or a slide must not count. With VoiceOver, the area reads as one tap area and each key is announced. Stop and see the result: it should say where you land, in plain words, by area. If a correction is recommended, turn it on, then type: keys you used to miss should hit, the pressed key and the bubble should show the key that types, and with VoiceOver direct touch the key read aloud should be the key that types. Check the far corners (Q, P, 123, return, and the number row if it is on) are still reachable. Check the emoji keyboard's search keys too. Then delete the practice taps: the correction should go back to none.",
        "Swipe offers another word: swipe \"into\", delete it, then swipe \"into\" again. The second time the large preview strip should offer another word, not the same one again.",
        "Deleting: delete one letter, then hold delete. Delete straight after a swipe.",
        "Delete to the start: type a few words, hold delete until they are gone. It should stop by itself, with one longer, stronger buzz and no more key buzzes or speech. Try again with text after the cursor, and across several lines.",
        "Delete by words: hold delete for about two seconds. It should switch from letters to whole words, speaking each word. Change the wait in Typing, Touch and hold, under Delete key.",
        "Arrow edges: on the More page, hold the left arrow at the start of the text and the right arrow at the end. Each should stop with one buzz. Hold the space bar and slide past either end of the text for one buzz.",
        "Autocorrect: type a word with a mistake, then press space. Delete straight after to get back what you typed.",
        "Bubble: press a letter. A bubble should appear above it, also for the far left and right keys (Q, P, A, L). Choose each bubble size in the theme editor, including Huge.",
        "Lines: in a theme, open Lines. Try each simple choice and look at the preview, then Choose lines: turn on single gaps, lines between keys in chosen rows, and a grid. Check lines on the letters, numbers and symbols pages, with and without the number row. Make the lines thick and see the keys move apart a little. Lines should never touch or cover a letter, and every key should still type when you tap it near its edge. Try a faint colour and read the warning, and try with VoiceOver and the biggest text size.",
        "Number row: turn on the extra row of numbers. It should sit apart from the letters. Try the gap and the line in the theme editor. Press a number: its bubble should appear above the key, over the large preview strip. Try a bigger bubble size and check a smaller one is used when it doesn't fit.",
        "Key spacing: in the theme editor, give two themes different space between keys. Switch themes on the More page, and check dark mode too. Swiping should still find the right words.",
        "Bottom row: check 123, space, More and return. There is no emoji key any more, so space is wider. The return key shows a symbol in plain fields, and the short word (Done, Go, Search, Send, Next and so on) in fields that ask for one, such as the address bar in Safari. In the theme editor, Choose keys, Return key as Go, Search, Send and so on, can give that state its own colours. Nothing changes until you do. The globe appears only when iOS asks for it.",
        "Same keys on every page: go from letters to numbers, symbols, More and saved text, and in the Accessible Emoji keyboard. The ABC key (123 on letters) and delete should stay exactly the same size and place on all of them, also with the extra number row on, and in the wide layout. Tap them from memory.",
        "Numbers and symbols: every key in the row with . , ? ! ' should be as wide as a letter key. The numbers page has a row of common symbols under the digits (# % * + = ~ < > € £). Check the keys are still big enough to hit, and that landscape drops that row.",
        "Hold 123: on the letters page, tap 123 for numbers, then hold it for about half a second to open Saved text. Letting go should type nothing. Change the time in Typing, Touch and hold, under 123 key. With VoiceOver, use the Saved text action on 123.",
        "Always say these keys: in Sound and speech, What it says, turn off Say each letter, then turn on Numbers, Space, Return, Delete and Symbols one at a time and type. Only those keys should be said, also when you slide over them. Try a key of your own, such as @.",
        "More page layout: no thick bar at the top (check this one again in every theme, dark and light, and with the preview strip on and off), and the arrows are whole. The pad is two rows of three equal keys: left, up, right, then previous word, down, next word. Check it in portrait and landscape, with Larger Text on, and on an iPad. Speak word and Speak sentence are above delete, Saved text, Paste and Read all are right of ABC, and Themes opens a list with a Back button.",
        "My words: in Typing, Spelling and capitals, open My words and names and add a word or a contact's name. Swipe it, then type it with one wrong letter. Both should give your word.",
        "Reordering: in Themes, Saved text, Favourite emoji, and a theme's Changes page (open it from the theme editor), tap Edit at the top right and drag the handles. Outside Edit, rows open as usual. In Edit, the red buttons delete. Deleting a theme asks first, and the last theme can't be deleted. With VoiceOver, use Move up and Move down in the actions menu, and listen for the announcement. Check that the theme in use and the dark mode theme stay the same after moving themes, and that the keyboard's Themes list on the More page has the new order. In the theme editor, Done should still leave the screen.",
        "Word suggestions: in Typing, Word suggestions, turn them on. Type \"th\" with taps: the strip should offer words that start with it, and tapping one replaces what you typed and adds a space, and speaks it. Delete straight after brings back \"th\". After a space it offers likely next words. Nothing should show in a password, email, web address or number field. Change how many words show (1, 2 or 3), the size, font, bold and colours, and check the preview matches. With VoiceOver, each is a button called Suggestion and the word. Check it with direct touch on and with Zoom.",
        "Menus: the main menu has Look, Typing, Sound and speech, Emoji and Help, each a heading with VoiceOver's rotor. Open every row and check each setting is on one page only: Size and layout, Swipe typing, Touch and hold, Spelling and capitals, Word suggestions, What it says, Voice, VoiceOver, Sounds and vibration, Emoji keyboard. With Larger Text on, nothing should be cut off. Open a theme from Themes: its page has Use this theme, Edit colours and keys, Rename, Duplicate, Share as a file and Delete. After Duplicate, you land on the copy's page and hear what happened.",
        "Accessible Emoji keyboard: add it in Settings, General, Keyboard, Keyboards, then switch to it with the globe key. There is no return key. Search is at the bottom left, the globe next to it (when iOS asks), the categories scroll along the bottom, and delete is in the bottom right corner. Favourites come first (up to 15), then Recent, then the categories, all in one grid across the full width. Swipe across the category bar sideways and up and down: the symbols must stay, and every one must still work. With VoiceOver, jump by heading (rotor set to Headings): each jump must read the right category name straight away, and the category buttons must not be headings.",
        "Emoji search: tap the magnifier under delete. The keyboard grows taller, the emoji show on the left two thirds of the top and what you typed on the right third, the letter keys are normal size, Cancel is where the globe was and Done is where return is. Change the search emoji size in Emoji, Emoji keyboard.",
        "Recents: tap some emoji, switch away and back. They should be in the Recent section right after the favourites, newest first, and tapping in the grid must not move it. Your favourites must not change. Without Full Access they only last until the keyboard closes.",
        "More page: tap More. Move the cursor with the arrows, including up and down in text with several lines, and by previous and next word. Put the cursor in a word and try Speak word and Speak sentence. Copy some text in another app and try Paste (it needs Full Access). Try Saved text and Read all.",
        "Speak last word: type a word, then hold More until you hear it. Letting go should not open the page. With VoiceOver, use the Speak last word action on More.",
        "VoiceOver keys: with VoiceOver on, touch M, then L and P. Each should read its own letter. Check the number row and the bottom row can be reached. With Direct touch off, set VoiceOver's Typing Style to Touch Typing and see whether lifting types the key. This may still need a double tap.",
        "Correction sound: in Sound and speech, Sounds and vibration, turn on Sound when a word is corrected. Type teh and a space. You should hear a short tink as it becomes the. Type a word correctly: no tink.",
        "VoiceOver speed: with VoiceOver and direct touch on, type a word, pause for ten seconds, then type another and press space. The word should be spoken almost at once, also the first one after opening the keyboard. Try it with autocorrect on and off. VoiceOver delete: with direct touch on, delete a few letters in the middle of a word. VoiceOver must not play its bump sound unless the cursor really is at the start. If it still does, try again with vibration and key click sounds off in Sound and speech, Sounds and vibration, and note whether it stops.",
        "Direct touch: turn on Direct touch with VoiceOver in Sound and speech, VoiceOver. With VoiceOver on, type and swipe as usual. Touch the keyboard, slide to hear keys and lift to type. If keys still read aloud and need double taps, turn on Direct Touch in the VoiceOver rotor. Alternative without the setting: Settings, Accessibility, VoiceOver, Typing, Typing Style: Touch Typing.",
        "Theme switching: on the More page tap Themes, choose a theme and check that the colours change, then tap Back.",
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
