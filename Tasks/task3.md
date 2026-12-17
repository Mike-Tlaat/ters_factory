# Task 3: Fix All Errors (Compile, Analyzer, Runtime, Red Screens)

## Goal
The app compiles, analyzes clean, and never shows a red error screen.

## Steps
1. Fix every item marked as an error in `Tasks/AUDIT.md`, starting with blockers.
2. Resolve dependency problems: version conflicts, missing packages, deprecated APIs. Update to compatible versions and migrate deprecated usage (for example `withOpacity` -> `withValues(alpha:)`, `MaterialStateProperty` -> `WidgetStateProperty`, `WillPopScope` -> `PopScope`, `textScaleFactor` -> `textScaler`) when the installed Flutter SDK requires it.
3. Fix runtime exceptions, especially:
   - Null check operator used on a null value; unsafe `!` and `late` usage.
   - `setState()` called after `dispose()` (guard with `mounted`).
   - `BuildContext` used across async gaps (use `if (!context.mounted) return;`).
   - Controllers, focus nodes, animation controllers, and stream subscriptions not disposed.
   - List index out of range, empty-list `.first`/`.last`, bad `int.parse`/`double.parse` (use `tryParse`).
   - Provider/Bloc/Riverpod lookup errors (provider not above the widget in the tree).
   - Navigation errors (route not found, wrong arguments type).
   - Missing `Scaffold`/`Material` ancestor for widgets that need one.
   - Database/storage initialization order problems.
4. Add global error handling so a failure never produces the red screen for the user:
   - `FlutterError.onError` and `PlatformDispatcher.instance.onError` in `main()`.
   - A custom `ErrorWidget.builder` that shows a calm, friendly fallback card (no stack trace) in release mode.
   - `try/catch` with user-friendly messages around I/O, network, and database calls.
5. Run `flutter analyze` until it reports **0 errors and 0 warnings**. Remove unused imports, variables, and dead code.

## Rules
- Fix root causes, not symptoms. Do not silence lints with `// ignore` unless truly necessary and explained in a comment.
- Do not change UI design in this task (that comes later).

## Done when
- [ ] `flutter analyze` shows no errors or warnings.
- [ ] `flutter build apk --debug` and `flutter build windows --debug` both succeed.
- [ ] Every screen opens without an exception in the console.
- [ ] Release mode never shows the red error screen.
- [ ] `PROGRESS.md` updated.
