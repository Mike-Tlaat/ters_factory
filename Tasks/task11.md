# Task 11: Final Verification, Builds and Report

## Goal
Prove that everything works, and leave a clear report.

## Steps
1. Clean and rebuild:
   - `flutter clean`
   - `flutter pub get`
   - `dart format .`
   - `flutter analyze` must report **no issues** (errors or warnings).
   - `flutter test` must pass; add widget tests for the critical flows if none exist (one Add form, one Edit form, one list screen).
2. Build and run:
   - `flutter build apk --release` (and run on an emulator or device if available)
   - `flutter build windows --release` (and run it)
3. Manual QA checklist, on both Android and Windows, in light and dark:
   - Open every screen from the inventory in `AUDIT.md`. No red screens, no overflow stripes, no console exceptions.
   - Resize the Windows window from minimum to maximized; rotate Android.
   - Every Add form: opens as a standalone page, all fields empty with faded hints, validation works, Save works, unsaved-changes guard works.
   - Every Edit form: pre-filled with real values, Save updates the item.
   - Delete flows confirm and can be undone.
   - Keyboard-only navigation on Windows works; Android back button works.
   - Text scale 1.5 and (if applicable) Arabic RTL look correct.
   - Cold start time and scrolling feel smooth (no obvious jank).
4. Search for leftovers:
   - `grep -rn "print(" lib/` (remove debug prints)
   - `grep -rn "TODO\|FIXME" lib/`
   - `grep -rn "Color(0x\|Colors\." lib/` outside the theme
   - `grep -rn "initialValue: '0'\|text: '0'" lib/`
5. Write the final report `Tasks/REPORT.md`:
   - Summary of what was wrong and what was fixed.
   - List of screens and form pages created or changed.
   - Any remaining known issues, with reasons and suggested next steps.
   - Commands to build and run for Android and Windows.

## Done when
- [ ] Analyzer: 0 issues. Tests pass. Both release builds succeed.
- [ ] The QA checklist is fully ticked in `REPORT.md`.
- [ ] No debug prints, TODOs, or hardcoded styles remain.
- [ ] The owner can open the app on Android and Windows and find it clean, calm, beautiful, and comfortable.
