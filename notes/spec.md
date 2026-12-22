# Keyboard spec

Draft 6, 2026-12-15. Updated after the fourth test on an iPhone 15 Pro Max.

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
| Keyboard extension | Draw keys, type, speak, arrows and tools, saved text |
| Emoji keyboard extension | A second keyboard, "Accessible Emoji", for emoji only. It shares settings, themes and speech through the app group. Code that both keyboards use lives in `Shared/`, emoji-only code in `Emoji/` |
| KeyboardCore | Shared layouts, themes, bulk styling, contrast maths and speech rules, tested without a phone |

The app saves settings to a shared App Group container, and the keyboard mostly reads them. It also saves a few things of its own in the same container: the theme chosen on its Themes list, and recent emoji. Apple's documentation says reading works without Full Access, but an Apple support reply says otherwise, so this is tested first too. If reading fails, the keyboard uses a built-in high-contrast theme and says why in the app.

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

The extra number row is kept visibly apart from the letters. Each theme has a gap size (10 points by default).

### Lines

Each theme has `KeyLines`: lines between rows (any gap on or off, or all), lines between the keys of a row (none, all rows, or chosen rows), one colour (default the text colour, with a contrast warning under 3 to 1 against the keyboard background) and a thickness of 1 to 8 points. Presets: none, under the number row only, between every row, grid (rows and keys). Rows are counted on the page shown: the number row is -1 and the rest start at 0, so a line under row 1 appears on every page that has a row after it (letters, numbers, symbols, custom layouts). A page with fewer rows shows only the lines it has. `KeyLines.rects(in:)` places each line in the gap between key frames, so lines never cover a key, label or touch area, and touches still go to the nearest key. Lines thicker than the key spacing widen the spacing for the whole theme (`Theme.effectiveKeySpacing`, used by every page so keys still line up); the editor says so. The number row line alone keeps its own gap and its old rule that it is never thicker than the number row gap. Old themes with `numberRowDivider` become the same line (`KeyLines(migrating:)`); new files also write `numberRowDivider` so older versions still open them and show that line. The Accessible Emoji keyboard's emoji pages use their own grid and draw no lines; only its search keyboard, which uses the shared key grid, shows them. Editor: Lines section with the presets, then Choose lines with a live preview.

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
- The bottom row on all three pages is: 123 (or ABC), space, More and return. There is no emoji key: emoji is a separate keyboard (see section 7), and the width it had went to the space bar. A globe (next keyboard) key sits after 123 only when iOS asks for one, and its width then goes to the space bar. The More key shows a small four-way arrows symbol (the SF Symbol arrow.up.and.down.and.arrow.left.and.right, in the key's text colour, scaled by the label size) instead of a word, and VoiceOver still calls it "More". The space bar takes the width that was saved. Return shows the ⏎ symbol, or the short word of the field's action (see below), and is as wide as the 123 key. VoiceOver says what it really does, such as "Send", "Go" or "Return". More opens the arrows and tools page, which also has a Saved text button. There is no separate saved text key.
- Delete and the key at the bottom left (123 on letters, ABC on every other page) never change size or place. The numbers, symbols, More and saved text pages, and the emoji keyboard, all take their frames from the letters page's geometry (`KeyboardGeometry` with `matching:` for the numbers and symbols pages, `PageKeyFrames` for the others; `PageKeyFrames` is anchored to the bottom edge, so a page that is taller than the letters page, because it also covers the preview strip or grows while searching, keeps these keys the same distance from the bottom), so it follows the number row, spacing, wide arrangement and iPad. On the numbers and symbols pages the whole bottom row and the two ends of the row above it (the #+= or 123 key where shift is, and delete) match the letters page too, and the rows above share the room that is left. Hold to repeat works for delete everywhere. On the other pages the content keeps clear of the delete column and sits above the bottom row, where ABC, and the globe when iOS asks for one, are drawn.
- Numbers page, following Apple's: 1 to 0; a row of common symbols (# % * + = ~ < > € £); - / : ; ( ) $ & @ "; then #+=, . , ? ! ' _ and delete (no ellipsis, so these six keys are wider than letter keys). Symbols page: [ ] { } # % ^ * + =; _ \ | ~ < > € £ ¥ •; then 123, " . , ? ! ' … and delete. On the symbols page every key in that row is as wide as a letter key. No symbol appears twice on a page. Key ids are unchanged apart from the new keys, so theme rules by id, category or column keep working; rules by row number on the numbers page now count the new symbol row as row 2, which moves the later rows down one. Five rows share the height the letters page has, so each upper row is about two thirds as tall as a letter row. When that would be under 30 points (a phone in landscape), the page falls back to Apple's four rows. The swipe decoder only ever looks at the letters page.
- Holding 123 on the letters page for 0.4 seconds (adjustable from 0.2 to 1.5 seconds in the app under Typing, Touch and hold, 123 key) opens the saved text page directly, and letting go types nothing. A tap still opens the numbers page. It is a separate time from More's because More must win against the half second resting delay, while 123 can wait a little longer so a normal tap never opens saved text by accident. VoiceOver users get a "Saved text" action on that key. It doesn't work with Type on touch.
- Holding More for more than a quarter of a second (adjustable from 0.1 to 1 second in the app under Typing, Touch and hold, as are the delete hold time and repeat speed) says the last word typed, even when speech of words is off, and letting go afterwards doesn't open the page. VoiceOver users get a "Speak last word" action on the More key. Speech still needs Full Access.
- A key types when the finger lifts. Typing on touch is an option, but it turns swipe typing off.
- Resting on a key briefly and then sliding lets the finger find another key before lifting. Moving straight away starts a swipe instead.
- Automatic capitals and double space for a period, both optional.
- Holding a letter shows accents as large choices inside the keyboard.
- Holding space and sliding moves the cursor.
- Adjustable delete repeat delay, hold time and repeat speed, and a second threshold (Typing, Touch and hold, 1 to 6 seconds, 2 by default, counted from first touch and never sooner than half a second after repeating starts). Before it, a held delete removes one character per repeat. After it, each repeat removes one whole word, with any spaces or punctuation after it (a line break is removed on its own), at a steady pace of 0.3 to 0.6 seconds that follows the repeat speed. Whole words were chosen over a faster repeat because the pace stays predictable, the person can stop on a word boundary, and each deleted word is spoken whole in the lower pitch, not letter by letter. Lifting the finger stops it, and at most one word too many goes.
- With VoiceOver direct touch, deleting must not make VoiceOver's boundary "bump". The cause hasn't been found without a phone. Nothing in the keyboard posts an accessibility notification when a letter is deleted, and the end-of-text signal (a warning haptic, only for a held delete, only when sure) is not used for a single delete. Section 4 lists what was changed to leave VoiceOver's tree alone, and the Try it list has a way to narrow it down. Checked again: when the finger lifts on delete with direct touch, the only visible element is the surface, which is never hidden or removed, its label is the fixed word "Keyboard" and it has no value. The per-key views stay untouched on every edit. So no change was made; a fixed value would add nothing.
- Holding delete (or an arrow held on the More page) stops repeating when nothing is left before the cursor, and plays one longer, stronger "end" haptic (a warning-style notification haptic, only with Full Access and haptics on) once. No more key haptics or delete speech after that. "Nothing left" is judged only when it is sure: the text field is empty, or iOS shows nothing before the cursor and the text around the cursor stays unchanged for a quarter of a second. Apps that hide their text never trigger it, so delete keeps working there. Dragging on the space bar gives the same end haptic once when the cursor reaches the start or end of the text iOS shows, and again only after the cursor has moved off the edge.
- The return key's spoken name follows the text field, such as "search" or "send". When the field's return key is anything but plain return (Go, Search, Send, Next, Done, Join, Route, Emergency call as "Call", Continue), the key shows that short word, shrunk to fit, instead of ⏎, and it updates whenever the field changes (viewWillAppear and textDidChange). A theme can style it with the selector "Return key as Go, Search, Send and so on" (`KeySelector.actionReturn`, matched by the key state `Key.wantsAction`), for example to make it blue like Apple's. With no such rule it looks exactly like the ordinary return key. Old themes and files load unchanged.
- A next keyboard key appears whenever iOS asks for one, between 123 and emoji.
- Autocorrect is optional and runs when a word is finished. Delete straight after a correction brings back what was typed. It uses a free component if one fits.
- No running suggestions while typing. Jonathan doesn't need them.
- Height is adjustable up to about half the screen. An extra number row is optional and off by default.
- QWERTY first. An optional layout with six keys per row, about 65 points wide each, is available too, in alphabetical order.
- Custom layout (Letter layout: Custom, edited under Look, Size and layout, Customize layout). The person chooses the keys of the letters, numbers and symbols pages: change text, spoken name and width (0.5 to 10, a letter is 1), delete, reorder within a row, move to another row, add or remove rows, add a character key (one to four characters; id is the character if free, else `custom.` and eight hex digits), any action key, or a copy of a key, and reset a page to QWERTY. Everything is possible without dragging, through VoiceOver actions (Move up, Move down, Move to row, Add a copy, Delete key). The pages are saved in `typing.customLayouts` (older files load with the QWERTY copies). `LayoutRules` keeps a page usable: no empty rows, widths 0.5 to 10, unique ids, one to four characters per character key, and every page keeps delete and a globe; letters keeps 123, space, return and More; numbers and symbols keep ABC. The app shows what is wrong and offers to fix it. The keyboard always repairs a page silently (missing keys are added at the end of the bottom row, delete above it), also when loading a file. The custom numbers page is used as it is on short keyboards (the extra symbol row is not dropped). Swipe typing, the emoji search keys and the page frames follow the custom letters page by key position and action; a letter that is missing just can't be swiped or searched for. Theme rules by id keep working, since ids never change when a key is edited.

### Word suggestions
- Off by default, and nothing changes for someone who leaves it off (no index is built, no work is done per key). Settings are `suggestions` in the settings file (`SuggestionSettings`: `enabled`, `count` 1 to 3, `textSize` 14 to 48, `font` system/rounded/serif/monospaced, `bold`, optional `textColor` and `backgroundColor` that otherwise follow the theme, `suggestsNextWords`). Older files load without it; backup restore clamps count and size. The page is Typing, Word suggestions, with a live preview and the theme editor's contrast words.
- While typing a word with taps, the preview strip offers the typed word first when it is a known word, then the most likely longer words (frequency, plus the word-pair data when the previous word is known). After one space it can offer likely next words. Words in `neverSuggest` are never offered unless added to My words. Not offered in secure, email, URL or number fields, where autocorrect is off, after a swipe, after a correction (the restore button has the room), or for pasted words.
- `WordSuggester` (KeyboardCore) is a sorted lowercase copy of the decoder's word list (about 1.3 MB, built in the background in about 50 ms, only when suggestions are on). A lookup takes about 40 microseconds on average and under 0.3 ms at worst on a Mac, so it runs on the main thread.
- Tapping a suggestion replaces the typed letters with the word and a space through `TextController`, speaks the word like a swiped word and keeps the case of what was typed (or the shift state for next words). Delete straight after, with "Delete removes a swiped word" on, brings back the typed letters (or removes a next word). Each suggestion is a button "Suggestion: word", at least 44 points tall, and takes direct touch like the other strip controls. Long words shrink to fit. Bold Text in iOS makes the text bold, as for keys. No typed text is saved or logged.

### Swipe typing

This is essential, because Jonathan uses it constantly. It is in the first release.

- Slide through the letters of a word and lift to type it. A space is added before the next word automatically.
- The finger's trail is drawn in a theme colour with adjustable thickness, or hidden.
- The finished word is spoken.
- Up to three other likely words appear in the preview strip in large text after a swipe. Tapping one swaps the word.
- Delete straight after a swipe removes the whole word. This can be turned off.
- Works with any theme, height and screen size, in portrait and landscape.
- VoiceOver normally takes over touches. The setting "Direct touch with VoiceOver" (off by default, in Sound and speech, VoiceOver) makes the key surface one VoiceOver element carrying the direct interaction trait (and "silent on touch"), with the per-key views hidden, because VoiceOver only honours the trait on the element it focuses. Touches then reach the keyboard's own handling: sliding says the key under the finger, as a VoiceOver announcement in VoiceOver's own voice (even if "characters" speech is off), lifting types, and swiping, accents and hold delete work as with VoiceOver off. VoiceOver's Typing Style set to Touch Typing is an alternative that needs no setting here. This needs testing on a real phone.
- With VoiceOver on and direct touch off, every key is a small real view laid over its key, so VoiceOver finds the right key and every row can be reached. Building frames by hand with accessibility frame conversion was unreliable inside a keyboard extension.
- VoiceOver's own typing styles (Touch Typing, Direct Touch Typing) are not known to work with the per-key views, and we can't tell why without a phone. What the code now guarantees: each key view has exactly the keyboard key trait, activating it types by the same path as a tap (`TouchController.accessibilityActivated`), and if VoiceOver sends a touch at the key's middle instead (the key views take no touches, so the surface receives it) that types the same key. A key reached both ways within a quarter of a second types once (`CommitDeduper`). The setting "Direct touch with VoiceOver" is the supported route, and it works.
- With direct touch on, the hidden per-key views are left alone on every edit, so VoiceOver has no reason to rebuild what it reads when a letter is deleted.
- Decoding happens on the device, and swipes are never saved while typing.
- Swipe practice (optional, Typing, Swipe typing). The app shows about 30 fixed common words one at a time (`SwipePractice.words`, with easily confused ones such as into/info, then/them, put/pit, and no two with the same path once doubles are dropped, so no good/god). The person swipes each on the real letters keyboard drawn by the shared key grid at the keyboard's own size: full screen width, height from `KeyboardSizing` (heightFraction, rows, strip), the strip's room above the keys, theme, key spacing, number row, custom layout, and the globe hidden on phones with a home indicator. It sits at the bottom of the screen. One finger only: a second finger drops that swipe; taps and very short paths say "Slide through the letters". The swipe area is one VoiceOver element with direct interaction, and each word is announced. Skip, Redo last word and Stop and see result are buttons.
- Analysis (`SwipePractice.analyse`, in KeyboardCore): the offset is the median, per axis, of start minus first letter and end minus last letter over all swipes (x in key pitches, y in row heights, each clamped to ±0.4); swipes starting or ending more than 1.5 units from their first or last key are left out. Words right first are counted without the offset, and with it by cross-validation (even swipes judged with the offset from the odd ones, and the reverse). The offset is recommended only if that gains at least 2 words, with at least 15 swipes; otherwise the recommendation is zero, because on public recordings a person's average offset helped nobody on average. The result page says how many words were right, how many with the correction, where they land in words, which words came out as what, and has "Use this correction" (preset to the recommendation, hidden when none helps) and "Delete practice swipes" (also resets the correction).
- The correction is `typing.swipeOffset` (old files load as zero; backup import clamps it to ±0.4). The keyboard subtracts it from the swipe path just before decoding, using the same row height as the decoder, never for taps or the trail.
- Practice swipes are saved only in the app's own container (Application Support, complete file protection, excluded from backup), never in the app group or the backup file. They hold only the practice words' paths. No logging, no network.
- Tap practice (optional, Typing, Touch and hold, row "Tap practice", also in Try it). The same practice keyboard view as swipe practice (`PracticeKeyboardView` in tap mode, the real key grid at the keyboard's size, one VoiceOver element with direct interaction, a second finger or a Zoom-cancelled touch drops the tap, swipe-to-go-back blocked) shows the page of the key to tap (letters, numbers or symbols, the numbers page dropping its extra row when short, as the keyboard does). About 40 fixed targets (`TapPractice.targets`: the 26 letters spread across the keyboard, space, delete, 123, and on the numbers and symbols pages 1 0 5 - / @ . , ? ! ' [ …; keys a custom layout lacks are left out) are shown large and announced one at a time ("Tap question mark, on the numbers page"). A tap is where the finger lifts (where it landed when Type when I touch a key is on); one that slid more than 0.6 of a key, or landed above the keys, says so and doesn't count. Skip, Redo last key, Stop and see result are buttons.
- Tap analysis (`TapPractice.analyse`, KeyboardCore): each tap is saved with its key's id and the page's key frames (`TapGrid`), so it can be judged later without the screen. Offsets are in key widths and row heights (`KeyboardGeometry.tapUnits`: a plain letter key's width and the bottom row's height, the same on every page), from the key's centre. The typical offset is the median per axis, leaving out slips (more than 1.5 units away) and wide keys (space, delete, 123). It also gives the offset for each third (left, middle, right) and each quarter of the height (top to bottom row), shown only with at least 4 taps. Candidates: no correction, one shift for everywhere, and a shift per third and per row (each area's median mixed with the overall one as if 2 more taps agreed with it, so a few odd taps can't swing it). Each is tested fairly (fit on even taps, judge odd ones, and the reverse) by counting taps that hit the wrong key. The single shift is recommended if it removes at least 3 wrong taps; the per-area one only if it also beats the single shift by at least 3. At least 20 taps are needed. Each value is limited to ±0.4. The result page says in words how many taps hit the wrong key as tapped and with the correction, where the person lands overall and by area, which taps missed and which keys were hit by mistake more than once. "Use this correction" turns it on or off; a finished fresh run sets it to the recommendation (and turns an earlier one off when none helps), as swipe practice does.
- The tap correction is `typing.tapCorrection` (`TapCorrection`: 3 values for x by third, 4 for y by quarter of the height, each ±0.4; old files load as zero; backup import clamps it). The keyboard hands it to `TouchPolicy`, and `TouchController` finds every key under a finger through `KeyboardGeometry.key(at:correctedBy:)`: the touch is moved back by the shift (smoothly between the middles of areas, so there is no jump at an area's edge) and kept inside the keyboard, so keys at the edges stay reachable. The key shown pressed, the bubble, the key VoiceOver direct touch announces and the key lifting types all come from the same corrected key. Drawing, accessibility element frames and swipe paths (which have `swipeOffset`) are not changed. The emoji keyboard's search keys share `TouchController`, so they use it too.
- Practice taps are saved only in the app's own container (Application Support, complete file protection, excluded from backup), only for our fixed targets, and deleted with "Delete practice taps" (which also turns the correction off).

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
- Always say these keys: a list of keys that are spoken even when character speech is off. Groups: Numbers, Symbols and punctuation, Space, Return and Delete, plus any single keys typed into a box in Sound and speech, What it says. They are stored as ordinary key selectors (a category or a set of key ids). A listed key behaves as if character speech were on for that key only: so Space still says only the finished word when word speech is on, and Delete says the deleted letter or word in the lower pitch. Resting a finger on a listed key to explore it says it too. Like all speech it needs Full Access.

Rules, following VoiceOver's habits:

- Capital letters are spoken as "cap A".
- Finishing a word with space says only the word. Finishing it with punctuation says the word, then the punctuation.
- Deleting "o" from "hello" says "o" in a lower pitch. With the extra option on, "hell" follows in the normal pitch.
- New speech interrupts old speech, so it never falls behind fast typing.
- The word is said before the text field is edited. Pressing space used to look up a correction, delete the typed word letter by letter through iOS, type the correction, and only then speak; now the correction is worked out from our own record, speech starts, and the edits follow. Delay measured by reasoning, not on a phone: the ordinary space path adds nothing between lift and speech except the audio session, which was switched off one second after each utterance and so switched on again, taking a noticeable moment, after any pause. With VoiceOver direct touch the session now stays ready for eight seconds, and it and the voice are warmed up when the keyboard appears (a silent utterance). Not changed: no touch-up delay is added to typing, we speak with AVSpeechSynthesizer (not VoiceOver announcements), and VoiceOver ducking is outside our control. Check on a phone.
- When an app hides its text, the keyboard uses its own record of what was typed since the cursor last moved. If that record is empty, it says nothing rather than guess.
- Voice, speed and volume can be changed. Other audio gets quieter while speaking and returns afterward.
- While VoiceOver is running, our speech is off by default to avoid two voices at once.

## 7. Emoji

Emoji is its own keyboard, "Accessible Emoji" (bundle id `com.jonathansieswerda.accessiblekeyboard.emoji`), added in Settings, General, Keyboard, Keyboards. The main keyboard has no emoji key. Both read the same settings file in the app group and use the same themes and speech.

- Uses the phone's own emoji font, with no image files, to save memory. The emoji list loads when the keyboard first appears, away from the main thread, and is dropped on a memory warning.
- Its height has its own setting (25 to 60 percent of the screen height, 40 by default) in the app under Emoji, Emoji keyboard. While searching it grows taller, to at most about 62 percent of the screen.
- The emoji keyboard has no return key. Its bottom row is: Search at the bottom left (where 123 is on the letters page), the globe after it (only when iOS asks for one, where it is on the letters page), the categories scrolling in the middle, and Delete in the bottom right corner (where return is). Delete no longer lines up with the main keyboard's delete, and the main keyboard's bottom row is unchanged. Space is left out. Frames come from `EmojiPageLayout`, built on `PageKeyFrames`. The search view's own Done key now only closes search; it no longer types a new line.
- One grid across the whole width scrolls above the bottom row: favourites first (up to 15, a block that only the person changes in the app, and the block never rearranges itself), then recent emoji, then every category. Favourites saved when the limit was ten still load, and a list saved when it was twenty keeps its first fifteen (the app drops the rest the next time it saves).
- Recent emoji are a section of that grid called "Recent", directly after the favourites, newest first, shown only when there are some. They are kept in a small file in the app group (`recent-emoji.json`) only with Full Access, and in memory for the session without it. The section is rebuilt only when the keyboard appears, so tapping an emoji never rearranges the grid under the finger. Search ignores it, so results keep their order. Recents never change the favourites.
- The category bar runs along the bottom, between the globe (or Search) and Delete. It has a button for the favourites and for Recent too. It scrolls sideways only: it can't be moved up or down (that was the old bug: the safe area added vertical scroll room, so a slanted drag hid every symbol). Each symbol is at least 44 points wide. Its buttons are keys, not headings.
- Headings: each section title in the grid is one heading element. Every section registers its own reuse identifier, so a heading view is never recycled for another section, its accessibility label is read from the title it shows, and it is set again as it appears. That fixed VoiceOver reading the wrong heading after jumping by heading. Jumping with a category button posts no accessibility notification (it used to post a layout change, which moved VoiceOver's focus); one is posted only when the sections themselves change.
- Theming the emoji keyboard: the theme editor has a fourth page, "Emoji keyboard" (`EmojiPart`, `KeyboardLayout.emojiKeyboard`), a mock with one pseudo-key for each part. Ids, which never change: `emoji.favourite`, `emoji.recent`, `emoji.cell` (all other emoji), `emoji.heading` (section headings), `emoji.search` (search button), `emoji.categoryBar` (strip behind the category buttons, no fill unless set), `emoji.category`, `emoji.categorySelected` (the category on screen), plus `backspace` and `nextKeyboard`, which are shared with the other pages. Without a rule: cells use the theme's base style, favourites and recent follow the other cells, search and categories look like delete, the selected category looks like the others, headings are bold in the base text colour. Only rules that name these parts (the keys picked by tapping, or the emoji choices in the menu) reach them; row, column, group and all-keys rules never do, so older themes look the same. Individual emoji are not styleable. Search results use the `emoji.cell` style.
- Emoji, Emoji keyboard, "Emoji keyboard bottom bar height" (`emojiCategoryBarHeight`): Automatic (0, the default) matches the letters keyboard's bottom row; otherwise 44 to 120 points. It sets the height of the whole bottom row (search, globe, categories, delete), which keeps its bottom edge, and the grid gets the rest.
- Long press an emoji with skin tones to choose one. Speaks the emoji name when speech is on.
- Search (the magnifier under delete): the keyboard grows taller. The top area shows the matching emoji (scrolling) on the left two thirds and the query on the right third. The letter keys take the letters page's own frames, so delete is exactly where it always is. Cancel sits where the globe is and Done where return is, and space fills the row between. Names match by the start of every typed word. Emoji size is set separately for the page and for search results (Emoji, Emoji keyboard).

## 8. Saved text

A page of large buttons that each type a saved piece of text, such as an email address, postal address or phone number.

- Each one has a short name, the text it types, and an optional emoji. They are added and ordered in the app.
- Opens from the Saved text button on the More page, or by holding 123. The name is spoken when speech is on.
- Buttons use the theme's colours.
- Not meant for passwords, because the text is stored without extra protection. The app says so.

## Arrows and tools page

Opens from the More key. Moving the cursor is the top priority here.

- The page covers the whole keyboard, including the room the preview strip uses on the letters page, which is hidden on this page. The old page left the strip showing as a thick bar above the arrows. The strip is also now underneath the pages in the stacking order, so it can't draw over them even if it were shown. A second, likelier cause was found for the band that stayed: on iOS 26 and later every scroll view draws a soft edge effect (a fade the height of a bar) over its own content along its top edge. The top row of arrows, Start, End and Themes live in the page's scroll view, while Speak word is a sibling of it, which is why only Speak word showed through. Every scroll view and collection view in both keyboards now switches all four edge effects off (`removeSystemScrollChrome`), and the More page also resets any stray scroll offset. This could not be seen without a phone, so it is reasoned from the stacking order and needs checking.
- The direction pad is two rows of three equal keys: left, up, right, then previous word, down, next word. All repeat when held, and each move speaks the character or words the cursor passed. Reaching the edge says "start" or "end". Previous and next word use the same word characters as word delete (`CursorMovement` and `DeleteRules` share them, with a test): spaces and punctuation first, then one word.
- Under the pad: start of paragraph, end of paragraph and Themes. The pad and this row take the room left of delete, at most 72 points tall each. When the room is too short for comfortable keys (landscape on a small phone), the pad keeps the room and the row below it scrolls.
- Up and down move to the same column in the previous or next line. A line here is the text between new line characters, because iOS doesn't tell keyboards where a long line wraps on screen.
- Above delete: Speak word and Speak sentence, which say the word or sentence the cursor is in (`CursorMovement.wordAtCursor`, `sentenceAtCursor`), from the text iOS shows. Like all speech they need Full Access.
- In the bottom row, right of ABC (and the globe): Saved text, Paste and Read all. Paste types what is on the clipboard and needs Full Access (it is dimmed without). Read all speaks the text iOS shows the keyboard, which may not be the whole message. Select all and Copy are not offered: a keyboard can't select or read a selection reliably.
- Themes opens a page of its own, a list with a Back button in the first bottom slot. The choice is remembered when Full Access is on. Leaving the page returns it to the tools.
- Everything is laid out by `ToolsPageLayout` from the letters page's key frames, so it adapts to the number row, wide layout, landscape and iPad, and is tested at several sizes.

## 9. Feedback

Optional click sounds and vibration, with a different feel for letters, space, delete and return. Both are treated as needing Full Access. Also optional (`correctionSound`, off by default): a short "tink" (`CorrectionChime`, made in code so its volume, 10 to 100 percent, and pitch, up to 12 semitones up or down, can be set; the app plays it as you change them) when autocorrect or a personal typo fix changes a word, so a correction can be told apart from a mistyped word. It plays even with key clicks off and with the ring switch on silent (audio session category playback, mixing with other audio), and with vibration on it adds a success haptic.

## 10. Dictation

The keyboard leaves Apple's button alone. Where a phone doesn't show one, the next keyboard key is the quickest route to it, and the setup guide explains that.

## 11. The app itself

- Follows Larger Text, Bold Text, Increase Contrast, Reduce Motion and dark mode.
- Every control works with VoiceOver and Voice Control, has a target of at least 44 by 44 points, and never relies on colour alone.
- Setup explains how to turn the keyboard on and what Full Access does.
- Lists that can be reordered (themes, saved text, favourite emoji, the changes in a theme, and the custom layout) use iOS's own reordering. The standard Edit button at the top right shows the drag handles and the delete buttons, and VoiceOver offers Move up and Move down in its actions menu, with an announcement. Outside Edit, rows open as usual. A theme's changes list is a page of its own (opened from a row in the theme editor), so the editor's Done only ever means leaving. The theme order is the order of `themes` in the settings file, so the keyboard's own Themes list follows it; the theme in use and the dark mode theme are stored by id and don't change when themes move.
- Menu structure of the app. The main menu has five sections with headings: Look (Themes; Size and layout), Typing (Swipe typing; Touch and hold; Spelling and capitals; Word suggestions; Saved text), Sound and speech (What it says; Voice; VoiceOver; Sounds and vibration), Emoji (Favourite emoji; Emoji keyboard) and Help (Setup; Try it; Backup and restore; About). Every setting is on exactly one page. A theme in the Themes list opens its own page: Use this theme, Edit colours and keys, Rename, Duplicate, Share as a file, Delete (not for the last theme, and always after asking). When "Type when I touch a key" is on, Swipe typing says so and names Touch and hold, where it is changed.
- With VoiceOver on, the keyboard's speech goes out as VoiceOver announcements, in VoiceOver's own voice, speed and volume (`SpeechController.announce`). The Voice page's settings apply when VoiceOver is off.
- Themes can be copied, renamed, exported and imported as files.
- A backup file holds every theme, setting, favourite and saved text, and, as optional fields, My words (added words, contact names and the names left out) and My typo fixes. Old backups without them restore as before and leave the current lists alone; new ones replace the lists, and Undo restore brings them back. Swipe practice is not included. The app warns that the file holds saved text and names from contacts, so it must be kept private.
- My words and My typo fixes (`my-words.json`, `personal-corrections.json` in the app group): the person's own words, first, middle and last names and nicknames from contacts (read only when asked, only the names kept), and typed-this-meant-that pairs. The app writes them, the keyboard reads them. They are not excluded from iCloud or computer device backups, like the settings, so they come to a new phone. A contact name the person deletes is remembered and not brought back by Update names. An unreadable file is copied aside, never written over, and a file unreadable only because the phone is locked is left alone.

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
