# Agent guide

Read this first if you are an AI coding session (or a new human) working in this repository. Keep it short and current; update it when something here stops being true.

## What this is

Accessible iOS Keyboard: a customizable iPhone and iPad keyboard for low vision (per-key styling, themes, big key bubbles, speech, swipe typing, autocorrect) plus a separate emoji keyboard and a settings app. Swift 6, iOS 18+, MIT licence. Not on the App Store; built with Xcode. Accessibility comes first in every change.

## Layout

- `App/`: the settings and theme app. `Keyboard/`: the main keyboard extension. `Emoji/`: the emoji keyboard extension. `Shared/`: code both keyboards use.
- `KeyboardCore/`: Swift package with layouts, themes, speech rules, swipe typing, autocorrect, and its tests.
- `Checks/`: Swift package that runs app and keyboard logic tests on a Mac.
- `project.yml` is the XcodeGen spec. `AccessibleKeyboard.xcodeproj` is generated from it.
- `scripts/` rebuild the word, word-pair and emoji lists (see `scripts/AGENTS.md`). `licenses/` and `THIRD_PARTY.md` record data licences.

## Commands

- `xcodegen generate` (set `DEVELOPMENT_TEAM` in the shell first to sign).
- `(cd KeyboardCore && swift test)`
- `(cd Checks && swift test)`
- Xcode builds and on-device behaviour (VoiceOver, Zoom, Full Access) need manual checks; say so.

## Rules

- No network code. Never log or save typed text.
- Every control works with VoiceOver, Larger Text and Zoom.
- New settings must still load older settings and theme files.
- Third-party data needs a compatible licence, recorded in `THIRD_PARTY.md`.
- Reuse existing open-source libraries and data where possible, but never at the cost of accessibility or quality.
- Edit `project.yml`, not the generated `.xcodeproj`, then regenerate.
- Do not commit `build/` or signing team IDs.

## Where things are

- Full spec: notes/spec.md. Research and install steps: notes/.
- Decisions: docs/decisions.md
- Current work: docs/handoff.md
- Plans: docs/plans/

## Working rules

- Before any medium or large change, write a plan to docs/plans/<short-name>.md and wait for approval.
- When a design decision is settled, add a dated entry to docs/decisions.md with the reason.
- At the end of a session, or when asked for a handoff, overwrite docs/handoff.md with: current goal, what is done, what is in progress, next steps, open questions, and files touched.
- After a change, run both test suites and report the result before saying the work is done.
- Never invent facts about this project. If something is unknown, ask.
- Never put account, credential, token or personal-workflow rules in this file or any project file.
