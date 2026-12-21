# Put the keyboard on your iPhone

You need your Mac, your iPhone, a cable and your normal Apple Account. A paid developer account isn't needed, but free installs stop working after 7 days. Installing again brings the keyboard back and keeps your settings, as long as you don't delete the app.

## Once only

1. On the Mac, open Xcode. Choose Xcode, Settings, then Accounts, and sign in with your Apple Account.
2. Connect the iPhone to the Mac with the cable. Unlock it and tap Trust.
3. On the iPhone, open Settings, Privacy & Security, Developer Mode, and turn it on. The iPhone restarts. If Developer Mode isn't listed, do step 1 of the next part first, then look again.

## Install

1. Open `AccessibleKeyboard.xcodeproj` in Xcode. If it's missing, run `xcodegen generate` in the project folder.
2. Select the project at the top of the left sidebar, then Signing & Capabilities.
3. Choose your name under Team, for AccessibleKeyboard, Keyboard and Emoji.
4. Choose your iPhone at the top of the window, then press Command-R.
5. If the iPhone says the developer isn't trusted, open Settings, General, VPN & Device Management, tap your account, and tap Trust. Then press Command-R again.

## Turn the keyboard on

1. On the iPhone, open Settings, General, Keyboard, Keyboards, Add New Keyboard, and choose Accessible Keyboard.
2. Tap Accessible Keyboard in the list and turn on Allow Full Access. Speech, sounds and vibration need it. The keyboard has no internet code and never saves what you type.
3. In any text field, hold the globe key and choose Accessible Keyboard.

## Add the emoji keyboard

Emoji is a second keyboard, because the main keyboard no longer has an emoji key.

1. On the iPhone, open Settings, General, Keyboard, Keyboards, Add New Keyboard, and under Third-Party Keyboards choose Accessible Emoji.
2. Tap Accessible Emoji in the list and turn on Allow Full Access. Recents, speech, sounds and vibration need it. Emoji still type without it.
3. In any text field, hold the globe key and choose Accessible Emoji. Its globe key takes you back.

The free account allows a limited number of App IDs for installs. The project now has three (the app and two keyboards). If installing fails with a message about App IDs, delete an old app you tested with and try again.

## What to check first

These can't be proven without a real phone:

1. Do typed letters, words and deleted letters get spoken?
2. If you change the theme in the app, does the keyboard change too?
3. Does swiping type the right words?
4. Do the arrow keys move the cursor, including past an emoji?
5. Is Apple's dictation button still in the bar below the keyboard?
6. Does the keyboard ever vanish or switch to Apple's by itself? That could mean it ran out of memory.

The app's Help section has Setup and Try it. Try it has a longer checklist, including the menus (Look, Typing, Sound and speech, Emoji, Help) and reordering with Edit.
