# Contributing

Thanks for helping. This keyboard is for people with low vision, so accessibility comes first in every change.

- **Bugs and ideas:** open an issue. Say which device, iOS version and settings you use, and whether VoiceOver, Zoom or Larger Text was on.
- **Changes:** keep them small and run both test suites before opening a pull request:

  ```bash
  (cd KeyboardCore && swift test)
  (cd Checks && swift test)
  ```

- **Rules the code keeps:**
  - No network code, and no logging or saving of typed text.
  - Every control works with VoiceOver, Larger Text and Zoom.
  - New settings must still load older settings and theme files.
  - Third-party data needs a compatible licence, recorded in `THIRD_PARTY.md`.
