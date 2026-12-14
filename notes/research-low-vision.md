# Research: low-vision typing

Gathered 2026-12-14 by a Sonnet subagent. AppleVis blocked automated reading, so evidence from forums is thin.

## What makes typing hard

- A 2024 study found that magnifiers push keys off the screen and that checking suggestions forces a shift of focus. It recommends speaking each key and word and showing larger suggestions close to the typing. Its design with magnified keys was 27.5% faster than gesture typing with voice feedback. [UIST 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11707649)
- An older tablet test recommends strong default contrast and an enlarged view of the pressed key. Read only as a search summary. [INCOBS](https://s1.incobs.de/tests-english/items/tablet-tests-with-low-vision-users-usability.html)

## Similar keyboards

| Keyboard | Price | Offers |
|---|---|---|
| [Bigger Keyboard](https://apps.apple.com/app/id6468843282) | $2.99 | Three sizes, themes, no Full Access |
| [Big Keys Keyboard](https://apps.apple.com/us/app/big-keys-keyboard/id1187555128) | $5.99 a month or $149 once | Adjustable sizes, speech, split layout |
| [The Big Keyboard](https://apps.apple.com/us/app/id6746368921) | $1.99 | Large text, fixed themes, glare complaints |
| [SuperKeys](https://apps.apple.com/us/app/superkeys-accessible-keyboard-with-assistive-keys/id917216287) | $12.99 | Custom colours and fonts |

None of the listings describes separate styling for each key, or styling by row, column or alternating pattern.

[KeyboardKit](https://github.com/KeyboardKit/KeyboardKit) is now closed source, with paid plans from $50 a month.

## Apple's own help

[Typing Feedback](https://support.apple.com/en-sg/111784) speaks characters and words. Hover Typing enlarges what is being typed. Whether either works with other keyboards is unconfirmed.

## Numbers used in the spec

- Text contrast: 4.5:1 minimum, 7:1 enhanced. [WCAG](https://www.w3.org/WAI/WCAG22/Understanding/contrast-enhanced.html)
- Borders and shapes: 3:1. [WCAG](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)
- Touch targets: 44 by 44 points by default on iPhone. [Apple](https://developer.apple.com/design/human-interface-guidelines/accessibility)
