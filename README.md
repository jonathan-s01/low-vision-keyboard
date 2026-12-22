# Accessible iOS Keyboard

A customizable keyboard for iPhone and iPad, made to make typing easier with low vision. It comes with an app for styling the keys, and a second keyboard just for emoji.

Status: early and in daily testing on an iPhone 15 Pro Max. It isn't on the App Store, so you build it yourself with Xcode.

## Features

**Look**
- Style each key's background, border, text colour, font weight, label size and corners, with contrast checks
- Style whole rows, columns, key types or alternating grids at once
- Themes, with automatic light and dark themes, plus export and import of theme files
- Large key bubbles, up to a huge size, styled per key
- A gap between the number row and the letters, and lines wherever you want them: between any rows, between keys, or a full grid, with your own colour and thickness

**Typing**
- Swipe typing that uses the previous word to guess better, and autocorrect that leaves your own text replacements alone
- My words: words you add, and names from your contacts (first, middle and last names and nicknames, only when you ask), which swipe typing and autocorrect then know
- Word suggestions (off by default): completions and likely next words in the large strip, from the bundled word list and your own words, never swear words. You choose 1, 2 or 3 words, size, font, bold and colours
- My typo fixes: your own list of "typed this, meant that" pairs, checked before the built-in fixes
- Optional swipe practice: swipe 30 words and, only if it clearly helps, the keyboard corrects for landing a little high, low, left or right
- Optional tap practice (Typing, Touch and hold): tap about 40 keys on the letters, numbers and symbols pages and, only if it clearly helps, the keyboard corrects for landing a little off, for example hitting ! when you aim for ?. It can differ across the keyboard, and you can turn it off or delete the practice data
- Labels in capitals by default, switchable
- An arrows page with cursor keys, word jumps, speak word and sentence, paste and read all
- Saved text for things you type often, like email addresses
- The return key shows Done, Go, Search and so on when the field asks for it
- Adjustable hold times for delete, which speeds up to whole words, and for the More and 123 keys

**Speech and VoiceOver**
- Speaks letters, words and deleted text (deletions in a lower pitch, like VoiceOver), with "cap" for capitals
- Always speak chosen keys, such as numbers
- Works with VoiceOver, with an optional direct touch mode so you can slide to hear keys and lift to type

**Emoji keyboard**
- Unicode's official categories and names, 15 favourites in your own order, recents and search

Apple's dictation button stays available in the bar below the keyboard.

## Privacy

The keyboards contain no network code. Typed text is never saved or logged. Swipe practice and tap practice keep only their own fixed practice words' swipes and where taps landed on the practice keys, in the app on this phone, outside backups, and you can delete them. Speech, sounds, vibration, paste and saving recents need Full Access, and the app explains what each one uses it for. Don't put passwords in saved text. Backup files include your saved text, My words with any contact names, and My typo fixes, so keep them private. Contact names are read only when you ask, only the names are kept, and they stay in the keyboard's private storage on the phone. My words and My typo fixes are saved as files in the app group, so, like the settings, they are part of an iCloud or computer backup of the phone and come with you to a new phone. They are never sent anywhere by the app.

Swipe typing and autocorrect never suggest swear words or slurs, though you can still type them letter by letter, and adding one to My words turns it back on.

The privacy policy is part of one privacy page for the website and all the apps, at https://jonathansieswerda.com/privacy/. Its source is site/privacy/index.html in the jonathansieswerda.com repository, on the privacy-page branch until it goes live. See [notes/app-store.md](notes/app-store.md) for what's left before the App Store.

## Install

You need a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen). A free Apple Account works, though free installs expire after 7 days. See [how to install it](notes/install-on-iphone.md).

## Build and test

```bash
xcodegen generate
(cd KeyboardCore && swift test)
(cd Checks && swift test)
```

Set `DEVELOPMENT_TEAM` in your shell before `xcodegen generate` to sign with your own team.

## Contents

- `App/`: the app for themes and settings
- `Keyboard/`: the main keyboard
- `Emoji/`: the emoji keyboard
- `Shared/`: code both keyboards use
- `KeyboardCore/`: layouts, themes, speech rules, swipe typing and autocorrect, with tests
- `Checks/`: runs the app and keyboard logic tests on a Mac
- `notes/`: spec, research and install steps
- `scripts/`: rebuild the word, word pair and emoji lists

## Credits and licence

The code is under the [MIT licence](LICENSE). The word lists, word pairs and emoji data come from other projects under their own licences, listed in [THIRD_PARTY.md](THIRD_PARTY.md) and `licenses/`.

Ideas, bug reports and fixes are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
