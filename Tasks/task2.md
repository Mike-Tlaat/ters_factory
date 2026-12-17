# Task 2: Baseline and Full Audit

## Goal
Understand the whole project and produce a complete inventory of every problem **before** changing anything.

## Steps
1. Read `pubspec.yaml`, `analysis_options.yaml`, and the folder structure under `lib/`. Note the state management, routing, and storage solutions used.
2. Run, and save the output of each:
   - `flutter --version`
   - `flutter pub get`
   - `flutter pub outdated`
   - `flutter analyze`
   - `flutter test` (if tests exist)
3. Try to build for both targets and record the errors:
   - `flutter build apk --debug`
   - `flutter build windows --debug`
4. Open every screen file and every route. List all screens in a table: screen name, file, route, purpose.
5. For each screen, record:
   - Compile or runtime errors.
   - Layout problems (overflow, unbounded constraints, cramped or messy spacing).
   - Whether it contains a form, and whether the form is inline, in a dialog, or a separate page.
   - Inputs that start with a real value such as `0` or a default text.
   - Hardcoded colors, sizes, or styles.
6. Write everything to `Tasks/AUDIT.md` with sections: Errors, Layout, Forms, Inputs, Style, Clutter. Mark each item with severity (blocker, high, medium, low).

## Rules
- Do not fix anything in this task. Audit only.
- Be exhaustive: every file in `lib/` must be looked at.

## Done when
- [ ] `Tasks/AUDIT.md` exists and covers every screen and every analyzer message.
- [ ] Screen inventory table is complete.
- [ ] Baseline analyzer and build outputs are saved for later comparison.
