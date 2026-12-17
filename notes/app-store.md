# Getting ready for the App Store

Done on the app-store-prep branch:

- Privacy manifests (`PrivacyInfo.xcprivacy`) for the app and both keyboards. All three say no tracking and no data collected, and give Apple's approved reasons for the two APIs the code uses:
  - App: the list of active keyboards (`UITextInputMode.activeInputModes`, used to open the emoji box with Accessible Emoji), reason 3EC4.1, custom keyboard app.
  - Both keyboards: time since boot (`ProcessInfo.systemUptime`, `CACurrentMediaTime`), used only to time presses and holds, reason 35F9.1, time between events in the app.
- The app and both keyboards now take their version from `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in project.yml. Before, the keyboards' Info.plist said 1.0 while the app said 0.1, and App Store Connect wants them to match. Raise both numbers for each upload.
- A Privacy policy link on the About screen that opens the Accessible Keyboard section of https://jonathansieswerda.com/privacy/. The page covers the website and every app, and is drafted on the privacy-page branch of the jonathansieswerda.com repository. The link works once that page is on the site.
- Swear words and slurs are never suggested by swipe typing or autocorrect (`blocked.txt`, see THIRD_PARTY.md).
- An empty app icon slot, `App/Assets.xcassets/AppIcon.appiconset`, set as the app icon.

Still to do:

1. Run `xcodegen generate`, then `(cd KeyboardCore && swift test)` and `(cd Checks && swift test)` on the Mac. These changes couldn't be built or tested where they were written.
2. Full Access off test on the iPhone: in Settings, General, Keyboard, Keyboards, turn off Allow Full Access for both keyboards. Then type in Notes with each one, swipe a word, use delete and the globe key, and open the More page. Typing must work; speech, sounds and paste are expected to be silent. Check whether your theme still shows: if it doesn't, the keyboard falls back to the standard look, which still passes.
3. App icon: a 1024 by 1024 pixel PNG with no transparency, saved as `App/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, with `"filename" : "AppIcon.png"` added to the image in Contents.json.
4. Put the privacy page live: merge the privacy-page branch of the jonathansieswerda.com repository into main.
5. Screenshots for iPhone, and iPad unless the app is made iPhone only (`TARGETED_DEVICE_FAMILY: "1"`).
6. In App Store Connect: privacy label "Data Not Collected", https://jonathansieswerda.com/privacy/ as the privacy policy link, and a support link (the contact page works).
