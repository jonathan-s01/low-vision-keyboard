# Decisions

Newest last. Each entry: date, decision, reason, alternatives considered, source. Add an entry when a design decision is settled.

## 2026-12-14: Write our own swipe decoder
- **Reason:** It compares the finger's path with the shape of each word. No ready-made Swift option was found, and the GPL licence of HeliBoard and CleverKeys doesn't suit a closed App Store app.
- **Alternatives:** HeliBoard, CleverKeys (GPL), the FUTO swipe model (kept as a possible later option).
- **Source:** notes/research-swipe.md, notes/spec.md (Release plan).

## 2026-12-15: Do not use KeyboardKit
- **Reason:** It is now closed source, and its emoji and theme features are paid.
- **Alternatives:** KeyboardKit.
- **Source:** notes/spec.md ("Who builds what"; spec draft dated 2026-12-15).

## 2026-12-15: Emoji is a separate keyboard, and the main keyboard has no emoji key
- **Reason:** The repo records what was done (commit dbc0148 added the Accessible Emoji keyboard and shared code in `Shared/`; commit 66b5c69 removed the emoji key and gave its width to space). The reason is not written down; add it if known.
- **Alternatives:** Not recorded.
- **Source:** commits dbc0148, 66b5c69; notes/spec.md (Parts); notes/install-on-iphone.md.

## 2026-12-16: Edit project.yml, never the generated .xcodeproj
- **Reason:** The Xcode project is generated from `project.yml` by XcodeGen and is not committed (`.gitignore`). The repo gives no further reason.
- **Alternatives:** Not recorded.
- **Source:** AGENTS.md (added in commit 9e498c7), .gitignore.

## 2026-12-17: Swipe typing and autocorrect never suggest swear words or slurs; the person's own words are never filtered
- **Reason:** Prepare for the App Store. The blocked list (`blocked.txt`) stops suggestions only. Words can still be typed letter by letter, and adding a word to My words turns it back on.
- **Alternatives:** Not recorded.
- **Source:** commit 9c75fe5 (2026-12-17), commit 46752c7 (2026-12-20, own words never filtered), notes/app-store.md, THIRD_PARTY.md.
