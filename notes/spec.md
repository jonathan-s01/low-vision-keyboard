# Keyboard spec

Draft 4, 2026-12-15. Updated after the second test on an iPhone 15 Pro Max.

Test devices: iPhone 15 Pro Max and an iPad. Jonathan uses VoiceOver, Zoom and Larger Text, so the keyboard has to work with all three. There is no paid Apple Developer account for now.

## Goal

An iPhone and iPad keyboard that someone with low vision can read, aim at and check without zooming in. Every visual part can be changed, and changing many keys takes a few taps.

## Limits set by iOS

These shape everything below. Sources are in [research-ios-limits.md](research-ios-limits.md).

1. **Key width is limited by the screen.** The keyboard can grow taller but never wider than the screen. A phone is roughly 390 to 440 points wide, so ten keys in a row get about 39 to 44 points each, including gaps. Much bigger keys need fewer keys per row, which means a different layout.
2. **No Apple autocorrect or predictions.** Other keyboards don't get them. We have to build our own.
3. **Speech needs Full Access**, according to Apple's documentation. The keyboard must still type normally without it. Speech inside a keyboard is not yet proven on a real phone, so it is tested first.
4. **The keyboard can read some nearby text, not all of it.** Apps may give it a short piece or nothing.
5. **Dictation belongs to Apple.** We can't start it or use the microphone. On most iPhones Apple's button is reported to stay in the bar below other keyboards. On iPhone Duo it is reported to disappear. Home button iPhones and iPads are unconfirmed.
6. **iOS switches to Apple's keyboard** in password fields, phone number pads and apps that block other keyboards.
7. **Memory is tight.** Apple publishes no limit, and reports suggest about 30 to 48 MB. iOS closes a keyboard that uses too much, so large background photos are risky.
8. **Nothing can be drawn above the keyboard's top edge.** Previews need space inside the keyboard.

## Parts

| Part | Job |
|---|---|
| App | Edit themes with a live preview, change settings, practise typing, guide setup |
| Keyboard extension | Draw keys, type, speak, show emoji |
| KeyboardCore | Shared layouts, themes, bulk styling, contrast maths and speech rules, tested without a phone |

The app saves settings to a shared App Group container, and the keyboard only reads them. Apple's documentation says reading works without Full Access, but an Apple support reply says otherwise, so this is tested first too. If reading fails, the keyboard uses a built-in high-contrast theme and says why in the app.

There is no network code and no analytics. Typed text is never saved.

## 1. Key appearance

Each key can have its own:

- background colour
- border colour and width
- text colour
- font weight, from regular to black
- label size
- corner roundness

The whole keyboard has a height. Each theme has its own background, key spacing (0 to 12 points, 4 by default) and bubble size. Older settings files carried one spacing and one bubble size for every theme, and loading one copies those values into every theme, so nothing looks different after an update.

Each key can also style its bubble, the large copy that appears above it while it is pressed: bubble colour, border colour, text colour and a size multiplier. These use the same groups and rules as everything else, in a "Bubble" part of the style editor. The theme's own bubble size (small, medium, large or huge) is chosen in a Bubble section of the theme editor, next to those per-key settings.

The extra number row is kept visibly apart from the letters. Each theme has a gap size (10 points by default) and an optional divider line with its own colour and thickness, drawn in the gap. Both show in the app's preview.

- Background: solid colour or gradient first. Photos come later, shrunk to fit the memory limit.
- Letter labels: always capitals by default, with a switch to make them follow shift. With labels always in capitals, the shift key itself must clearly show whether shift is on.
- Every colour is free to choose, with a full picker and hex codes. Starting themes are only starting points.

## 2. Smart styling

A theme is one base style plus an ordered list of rules. Each rule picks a group of keys and changes only the properties it sets. Later rules win, so a single-key change sits on top of a row change.

Groups:

- all keys
- a row or a column
- alternating rows or columns
- checkerboard
- vowels, consonants, numbers, punctuation, action keys, space bar
- any keys tapped in the preview

Flow: choose a group, see it outlined in the preview, change its style, done. Undo and redo cover every change. Rules can be reordered, turned off or deleted.

Columns count keys from the left in each row. Rows are offset on a QWERTY keyboard, so a column is a slanted line of keys.

## 3. Contrast help

- Shows the contrast ratio of text against its key while editing.
- Warns below 7:1 and lists the affected keys. It never blocks a choice.
- "Fix it" switches the text to black or white, whichever is clearer.
- Warns when a key's border and fill both fall below 3:1 against the keyboard background.

Starting themes: white on black with outlines, yellow on black, black on white, black on cream, and alternating columns. Dark themes have no bright key fills, because reviews of similar keyboards complain about glare. Light and dark themes can be paired to follow the phone's setting.

## 4. Typing

- Letters, numbers and symbols pages, shift, caps lock, space, return, delete with repeat.
- The bottom row on all three pages is: 123 (or ABC), emoji, space, More and return. A globe (next keyboard) key sits after 123 only when iOS asks for one, and its width then goes to the space bar. The More key shows a small four-way arrows symbol (the SF Symbol arrow.up.and.down.and.arrow.left.and.right, in the key's text colour, scaled by the label size) instead of a word, is as wide as the emoji key, and VoiceOver still calls it "More". The space bar takes the width it saved. Return shows the ⏎ symbol and is as wide as the 123 key. VoiceOver says what it really does, such as "Send", "Go" or "Return". More opens the arrows and tools page, which also has a Saved text button. There is no separate saved text key.
- Delete and the key at the bottom left (123 on letters, ABC on every other page) never change size or place. The numbers, symbols, More, emoji and saved text pages all take their frames from the letters page's geometry (`KeyboardGeometry` with `matching:` for the numbers and symbols pages, `PageKeyFrames` for the others), so it follows the number row, spacing, wide arrangement and iPad. On the numbers and symbols pages the whole bottom row and the two ends of the row above it (the #+= or 123 key where shift is, and delete) match the letters page too, and the rows above share the room that is left. Hold to repeat works for delete everywhere. On the other pages the content keeps clear of the delete column and sits above the bottom row, where ABC, and the globe when iOS asks for one, are drawn.
- Numbers page, following Apple's: 1 to 0; a row of common symbols (# % * + = ~ < > € £); - / : ; ( ) $ & @ "; then #+=, _ . , ? ! ' … and delete. Symbols page: [ ] { } # % ^ * + =; _ \ | ~ < > € £ ¥ •; then 123, " . , ? ! ' … and delete. Every key in those rows is as wide as a letter key. No symbol appears twice on a page. Key ids are unchanged apart from the new keys, so theme rules by id, category or column keep working; rules by row number on the numbers page now count the new symbol row as row 2, which moves the later rows down one. Five rows share the height the letters page has, so each upper row is about two thirds as tall as a letter row. When that would be under 36 points (a phone in landscape), the page falls back to Apple's four rows. The swipe decoder only ever looks at the letters page.
- Holding 123 on the letters page for 0.4 seconds (adjustable from 0.2 to 1.5 seconds in the Typing settings, under 123 key) opens the saved text page directly, and letting go types nothing. A tap still opens the numbers page. It is a separate time from More's because More must win against the half second resting delay, while 123 can wait a little longer so a normal tap never opens saved text by accident. VoiceOver users get a "Saved text" action on that key. It doesn't work with Type on touch.
- Holding More for more than a quarter of a second (adjustable from 0.1 to 1 second in the Typing settings, as are the delete hold time and repeat speed) says the last word typed, even when speech of words is off, and letting go afterwards doesn't open the page. VoiceOver users get a "Speak last word" action on the More key. Speech still needs Full Access.
- A key types when the finger lifts. Typing on touch is an option, but it turns swipe typing off.
- Resting on a key briefly and then sliding lets the finger find another key before lifting. Moving straight away starts a swipe instead.
- Automatic capitals and double space for a period, both optional.
- Holding a letter shows accents as large choices inside the keyboard.
- Holding space and sliding moves the cursor.
- Adjustable delete repeat delay, hold time and repeat speed, and a second threshold (Typing settings, 1 to 6 seconds, 2 by default, counted from first touch and never sooner than half a second after repeating starts). Before it, a held delete removes one character per repeat. After it, each repeat removes one whole word, with any spaces or punctuation after it (a line break is removed on its own), at a steady pace of 0.3 to 0.6 seconds that follows the repeat speed. Whole words were chosen over a faster repeat because the pace stays predictable, the person can stop on a word boundary, and each deleted word is spoken whole in the lower pitch, not letter by letter. Lifting the finger stops it, and at most one word too many goes.
- Holding delete (or an arrow held on the More page) stops repeating when nothing is left before the cursor, and plays one longer, stronger "end" haptic (a warning-style notification haptic, only with Full Access and haptics on) once. No more key haptics or delete speech after that. "Nothing left" is judged only when it is sure: the text field is empty, or iOS shows nothing before the cursor and the text around the cursor stays unchanged for a quarter of a second. Apps that hide their text never trigger it, so delete keeps working there. Dragging on the space bar gives the same end haptic once when the cursor reaches the start or end of the text iOS shows, and again only after the cursor has moved off the edge.
- The return key's label follows the text field, such as "search" or "send".
- A next keyboard key appears whenever iOS asks for one, between 123 and emoji.
- Autocorrect is optional and runs when a word is finished. Delete straight after a correction brings back what was typed. It uses a free component if one fits.
- No running suggestions while typing. Jonathan doesn't need them.
- Height is adjustable up to about half the screen. An extra number row is optional and off by default.
- QWERTY first. An optional layout with six keys per row, about 65 points wide each, is available too, in alphabetical order.

### Swipe typing

This is essential, because Jonathan uses it constantly. It is in the first release.

- Slide through the letters of a word and lift to type it. A space is added before the next word automatically.
- The finger's trail is drawn in a theme colour with adjustable thickness, or hidden.
- The finished word is spoken.
- Up to three other likely words appear in the preview strip in large text after a swipe. Tapping one swaps the word.
- Delete straight after a swipe removes the whole word. This can be turned off.
- Works with any theme, height and screen size, in portrait and landscape.
- VoiceOver normally takes over touches. The setting "Direct touch with VoiceOver" (off by default, in the Speech screen) makes the key surface one VoiceOver element carrying the direct interaction trait (and "silent on touch"), with the per-key views hidden, because VoiceOver only honours the trait on the element it focuses. Touches then reach the keyboard's own handling: sliding says the key under the finger (even if "characters" speech is off), lifting types, and swiping, accents and hold delete work as with VoiceOver off. VoiceOver's Typing Style set to Touch Typing is an alternative that needs no setting here. This needs testing on a real phone.
- With VoiceOver on and direct touch off, every key is a small real view laid over its key, so VoiceOver finds the right key and every row can be reached. Building frames by hand with accessibility frame conversion was unreliable inside a keyboard extension.
- Decoding happens on the device, and swipes are never saved.

## 5. Large preview strip

An optional strip at the top of the keyboard. It shows the current word in large text and the key under the finger. It uses the theme's colours and can be turned off to save height.

A separate option shows a bubble, a large copy of the pressed key, above the finger, inside the keyboard. On a top row key, including the number row, it draws over the strip, because iOS only stops drawing above the keyboard's own top edge. When the chosen size doesn't fit above the key, the largest smaller size that does is used. If none fits, it fills the room above the key (at least 36 points), and only with less room than that does it go beside the key. Huge always sits beside the finger. It never takes touches. Each theme sets its size: small, medium, large or huge. Huge is about three key widths wide and most of the keyboard high, and it is placed on the side of the finger with more room, so it never covers the pressed key. Each key can scale it and change its colours through theme rules.

## 6. Speech

Each item has its own switch:

- characters as they are typed: on
- each word when it is finished with a space, punctuation or a swipe: on
- the character that was deleted, in a lower pitch: on
- what remains of the word after each delete: off, available as an option
- names of emoji and saved text: on
- Always say these keys: a list of keys that are spoken even when character speech is off. Groups: Numbers, Symbols and punctuation, Space, Return and Delete, plus any single keys typed into a box in the Speech screen. They are stored as ordinary key selectors (a category or a set of key ids). A listed key behaves as if character speech were on for that key only: so Space still says only the finished word when word speech is on, and Delete says the deleted letter or word in the lower pitch. Resting a finger on a listed key to explore it says it too. Like all speech it needs Full Access.

Rules, following VoiceOver's habits:

- Capital letters are spoken as "cap A".
- Finishing a word with space says only the word. Finishing it with punctuation says the word, then the punctuation.
- Deleting "o" from "hello" says "o" in a lower pitch. With the extra option on, "hell" follows in the normal pitch.
- New speech interrupts old speech, so it never falls behind fast typing.
- When an app hides its text, the keyboard uses its own record of what was typed since the cursor last moved. If that record is empty, it says nothing rather than guess.
- Voice, speed and volume can be changed. Other audio gets quieter while speaking and returns afterward.
- While VoiceOver is running, our speech is off by default to avoid two voices at once.

## 7. Emoji

- Its own page, with large emoji and an adjustable size.
- A block of 10 favourites comes first. Jonathan picks the emoji and their order in the app, and the block never rearranges itself. This replaces recents.
- Categories first, then skin tones and search by name.
- Speaks the emoji name when speech is on.
- Uses the phone's own emoji font, with no image files, to save memory.

## 8. Saved text

A page of large buttons that each type a saved piece of text, such as an email address, postal address or phone number.

- Each one has a short name, the text it types, and an optional emoji. They are added and ordered in the app.
- Opens from the Saved text button on the More page. The name is spoken when speech is on.
- Buttons use the theme's colours.
- Not meant for passwords, because the text is stored without extra protection. The app says so.

## Arrows and tools page

Opens from the More key. Moving the cursor is the top priority here.

- Very large left and right arrows, which repeat when held.
- Word left, word right, start of paragraph and end of paragraph.
- Each move speaks the character or words the cursor passed. Reaching the edge of the visible text says "start" or "end".
- Up and down move to the same column in the previous or next line. A line here is the text between new line characters, because iOS doesn't tell keyboards where a long line wraps on screen. The column counts characters from the start of the line. With no line above or below in the text iOS shows, the cursor goes to the start or the end. Each move says the line it lands in.
- A Saved text button opens the saved text page.
- The arrows are laid out like a direction pad (left and right tall, up and down stacked between them), drawn as SF Symbols that scale with their key. The pad is sized to fit the page's visible room, so it is whole at every screen size, in landscape and on an iPad. Each key is at most 56 points tall and 1.8 times as wide, and the pad is centred. The other buttons scroll below it.
- "Read sentence" speaks the last sentence, and "Read all" speaks all the text iOS shows the keyboard. That may not be the whole message.
- Theme buttons switch looks quickly. The choice is remembered when Full Access is on.

## 9. Feedback

Optional click sounds and vibration, with a different feel for letters, space, delete and return. Both are treated as needing Full Access.

## 10. Dictation

The keyboard leaves Apple's button alone. Where a phone doesn't show one, the next keyboard key is the quickest route to it, and the setup guide explains that.

## 11. The app itself

- Follows Larger Text, Bold Text, Increase Contrast, Reduce Motion and dark mode.
- Every control works with VoiceOver and Voice Control, has a target of at least 44 by 44 points, and never relies on colour alone.
- Setup explains how to turn the keyboard on and what Full Access does.
- Lists that can be reordered (the changes in a theme, saved text, favourite emoji) use iOS's own reordering. A Reorder button turns on the drag handles, and VoiceOver offers Move up and Move down in its actions menu. Swiping a row deletes it. The button says Reorder, not Edit, and is separate from a screen's own Done button.
- Themes can be copied, renamed, exported and imported as files.
- A backup file holds every theme, setting, favourite and saved text, and can restore them. The app warns that the file contains the saved text.

## Release plan

1. **Phone test.** A bare keyboard that checks speech, shared settings, readable text, dictation and memory on a real iPhone. The results can change this spec.
2. **First release.** Everything above, including swipe typing, autocorrect, the arrows and tools page, emoji search, wide keys, light and dark themes, theme files and backup.
3. **Later.** Photo backgrounds, the FUTO swipe model if it proves better, other languages, App Store.

Jonathan tests on a real phone. Everything before that relies on builds and automatic tests.

## Who builds what

| Work | Builder | Check |
|---|---|---|
| Contrast maths, key groups, emoji data, theme files | Local model | Tests written first, then Claude reviews the change |
| Keyboard, swipe typing, speech and app screens | Sonnet subagents | Simulator tests and screenshots |
| Design, integration, privacy and final review | Claude | Full test run, then Jonathan on a real phone |

KeyboardKit is not used. It is now closed source, and its emoji and theme features are paid.

## Done means

- Every key on every page can be styled alone or through a group, and the keyboard matches the app's preview.
- All listed speech cases pass tests and are heard correctly on a real iPhone.
- The keyboard types normally with Full Access off.
- Every starting theme has at least 7:1 text contrast on every key.
- Ten minutes of typing and emoji browsing on a real iPhone never makes iOS close the keyboard.
- VoiceOver can read and type with every key, including the number row and the bottom row, and touching M reads M.
- The bubble appears above every key that has room, including the far left and right keys.
- Swiped common words are right most of the time. On 3,323 published recordings of real swipes, the first version got the right word first 80% of the time, and in its top three 88% of the time. With the word before it as context, 82% and 89%. These weren't recorded on this keyboard.
