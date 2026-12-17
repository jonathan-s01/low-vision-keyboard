# Agent guide

Read this first if you are an AI coding session (or a new human) working in this repository. Keep it short and current; update it when something here stops being true.

## What this is

Accessible iOS Keyboard: a customizable iPhone and iPad keyboard for low vision (per-key styling, themes, big key bubbles, speech, swipe typing, autocorrect) plus a separate emoji keyboard and a settings app. Swift 6, iOS 18+, MIT licence. Not on the App Store; built with Xcode.

## Who it is for

People with low vision, and the owner, Jonathan, who tests it daily on an iPhone 15 Pro Max. Accessibility comes first in every change.

## Layout

- `App/`: the settings and theme app. `Keyboard/`: the main keyboard extension. `Emoji/`: the emoji keyboard extension. `Shared/`: code both keyboards use.
- `KeyboardCore/`: Swift package with layouts, themes, speech rules, swipe typing, autocorrect, and its tests.
- `Checks/`: Swift package that runs app and keyboard logic tests on a Mac.
- `project.yml` is the XcodeGen spec. `AccessibleKeyboard.xcodeproj` is generated from it.
- `scripts/` rebuild the word, word-pair and emoji lists. `licenses/` and `THIRD_PARTY.md` record data licences.
- `notes/`: spec, research, and `install-on-iphone.md`.

## Commands

- `xcodegen generate` (set `DEVELOPMENT_TEAM` in the shell first to sign).
- `(cd KeyboardCore && swift test)`
- `(cd Checks && swift test)`
- Run both test suites before calling a change done. Xcode builds and on-device behaviour (VoiceOver, Zoom, Full Access) need manual checks; say so.

## Rules

- No network code. Never log or save typed text.
- Every control works with VoiceOver, Larger Text and Zoom.
- New settings must still load older settings and theme files.
- Third-party data needs a compatible licence, recorded in `THIRD_PARTY.md`.
- Edit `project.yml`, not the generated `.xcodeproj`, then regenerate.
- Do not commit `build/` or signing team IDs.
