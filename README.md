# Accessible iOS Keyboard

A fully customizable visual keyboard for iPhone that makes typing easier with low vision. The name is a working title.

Status: first version built, not yet tried on a phone. See the [keyboard spec](notes/spec.md) and [how to install it](notes/install-on-iphone.md).

## What it should do

**Look**
- Set each key's background, border, text colour, font weight and contrast
- Customize the keyboard's own background

**Smart setup**
- Style whole rows, columns or alternating grids at once, without editing every key

**Speak while typing**
- Speak letters, words and characters, each of which can be turned on or off
- Speak what is left of a partial word while deleting, where iOS lets the keyboard see the text field
- Where it can't, skip that or use a simpler, less exact version

**Dictation and emoji**
- Use Apple's dictation button in the bar below the keyboard
- Include its own emoji keyboard

**More accessibility features**
- Other helpful ideas, to be proposed and chosen

What iOS allows is covered in the [research notes](notes/research-ios-limits.md).

## Contents

- `App/`: the app for editing themes and settings
- `Keyboard/`: the keyboard itself
- `KeyboardCore/`: shared layouts, themes, speech rules, swipe typing and autocorrect
- `Checks/`: runs the app and keyboard logic tests on a Mac
- `notes/`: spec, research and install steps
- `THIRD_PARTY.md` and `licenses/`: credits for the word and emoji lists

## Build and test

Needs Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
(cd KeyboardCore && swift test)
(cd Checks && swift test)
```

## How work gets done

- **Sonnet subagents**: the default for delegated work that needs judgement, such as research, writing code and review.
- **Local model**: bulk or repetitive work, and small coding chores that a command can verify. It runs in Ollama, with `qwen4:latest` as the main model and `qwen3-coder:30b` as the lighter, text-only fallback.
- **Main Claude session**: planning, ambiguous decisions and checking what the others return.
