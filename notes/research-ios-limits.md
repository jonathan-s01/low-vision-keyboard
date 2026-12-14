# Research: what iOS allows

Gathered 2026-12-14 by a Sonnet subagent. Not yet tested on a phone.

## Documented by Apple

- Without Full Access there is no microphone or speaker, and the shared container is read-only. [Open access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard)
- A keyboard must work without Full Access, offer a way to the next keyboard, and not launch apps other than Settings. [App Review 4.4.1](https://developer.apple.com/app-store/review/guidelines/)
- Other keyboards don't appear in password fields or phone pads, and apps can block them. Height can be changed. Nothing can be drawn above the top edge. [Archived keyboard guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)
- Text near the cursor is optional and may be missing. [Text interactions](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards)

## Reported on Apple's developer forums

- No public way to start dictation or use the microphone. On iPhone Duo the dictation button disappears under other keyboards. [Thread](https://developer.apple.com/forums/thread/854736)
- An Apple reply says shared settings need Full Access, which conflicts with the documentation. Seen only in a search preview. [Thread](https://developer.apple.com/forums/thread/812091)

## Unproven, so test on a phone

- Speech with Full Access on and off
- Reading shared settings with Full Access off
- Text returned after a delete in Notes, Messages, Safari and Mail
- The memory limit, usually reported as 30 to 48 MB
- Which iPhones show the dictation button
- VoiceOver typing on our keys
- Whether a free Apple ID can install a keyboard with shared settings. Free installs are reported to expire after 7 days.
