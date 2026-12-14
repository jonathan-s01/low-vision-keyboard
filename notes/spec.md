# Keyboard spec

Draft 1, 2026-12-14. Items marked **Open** depend on Jonathan's answers. The default listed is what gets built if there is no answer.

## Goal

An iPhone keyboard that someone with low vision can read, aim at and check without zooming in. Every visual part can be changed, and changing many keys takes a few taps.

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

The whole keyboard has a background, a height, and a gap size between keys.

- **Open:** background types. Default: solid colour and gradient first. Photos come later, shrunk to fit the memory limit.
- **Open:** letter labels. Default: they show capitals only when shift is on.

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
- A key types when the finger lifts, and sliding to another key before lifting corrects a miss. **Open:** type on touch instead.
- Automatic capitals and double space for a period, both optional.
- Holding a letter shows accents as large choices inside the keyboard.
- Holding space and sliding moves the cursor.
- Adjustable delete repeat delay and hold time.
- The return key's label follows the text field, such as "search" or "send".
- A next keyboard key appears whenever iOS asks for one.
- **Open:** suggestions and autocorrect. Default: in the second release, as up to three large words that can be spoken.
- **Open:** a wide-key layout. Default: QWERTY first, then an optional layout with six keys per row, about 65 points wide each.
- Not planned: swipe typing.

## 5. Large preview strip

An optional strip at the top of the keyboard. It shows the current word in large text and the key under the finger. It uses the theme's colours and can be turned off to save height.

## 6. Speech

Each item has its own switch:

- characters as they are typed
- each word when it is finished
- the character that was deleted
- what remains of the word after a delete
- emoji names

Rules:

- Finishing a word with space says only the word. Finishing it with punctuation says the word, then the punctuation.
- Deleting "o" from "hello" says "o, hell".
- New speech interrupts old speech, so it never falls behind fast typing.
- When an app hides its text, the keyboard uses its own record of what was typed since the cursor last moved. If that record is empty, it says nothing rather than guess.
- Voice, speed and volume can be changed. Other audio gets quieter while speaking and returns afterward.
- While VoiceOver is running, our speech is off by default to avoid two voices at once.

## 7. Emoji

- Its own page, with large emoji and an adjustable size.
- Categories, recents, skin tones and search by name.
- Speaks the emoji name when speech is on.
- Uses the phone's own emoji font, with no image files, to save memory.

Recents need the keyboard to save data, so without Full Access they last only until the keyboard closes.

## 8. Feedback

Optional click sounds and vibration, with a different feel for letters, space, delete and return. Both are treated as needing Full Access.

## 9. Dictation

The keyboard leaves Apple's button alone. Where a phone doesn't show one, the next keyboard key is the quickest route to it, and the setup guide explains that.

## 10. The app itself

- Follows Larger Text, Bold Text, Increase Contrast, Reduce Motion and dark mode.
- Every control works with VoiceOver and Voice Control, has a target of at least 44 by 44 points, and never relies on colour alone.
- Setup explains how to turn the keyboard on and what Full Access does.
- Themes can be copied, renamed, exported and imported as files.

## Release plan

1. **Phone test.** A bare keyboard that checks speech, shared settings, readable text, dictation and memory on a real iPhone. The results can change this spec.
2. **First release.** Typing, per-key and bulk styling, starting themes, contrast help, speech, preview strip and basic emoji.
3. **Second release.** Suggestions and autocorrect, wide-key layout, emoji search, automatic light and dark themes, theme files.
4. **Later.** Photo backgrounds, iPad layout, other languages, App Store.

## Who builds what

| Work | Builder | Check |
|---|---|---|
| Contrast maths, key groups, emoji data, theme files | Local model | Tests written first, then Claude reviews the change |
| Keyboard, speech and app screens | Sonnet subagents | Simulator tests and screenshots |
| Design, integration, privacy and final review | Claude | Full test run, then Jonathan on a real phone |

KeyboardKit is not used. It is now closed source, and its emoji and theme features are paid.

## Done means

- Every key on every page can be styled alone or through a group, and the keyboard matches the app's preview.
- All listed speech cases pass tests and are heard correctly on a real iPhone.
- The keyboard types normally with Full Access off.
- Every starting theme has at least 7:1 text contrast on every key.
- Ten minutes of typing and emoji browsing on a real iPhone never makes iOS close the keyboard.
- VoiceOver can read and type with every key.
