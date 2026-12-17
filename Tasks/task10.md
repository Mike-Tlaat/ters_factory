# Task 10: UX Quality, Feedback, Accessibility and RTL/Arabic

## Goal
The app should feel smooth, forgiving, and effortless. Apply the highest comfort standards.

## 1. Every screen has all four states
- **Loading**: skeleton/shimmer or a calm centered indicator (never a blank screen).
- **Empty**: friendly illustration or icon, one short sentence, one clear action button.
- **Error**: short human message, a Retry button, no stack traces.
- **Content**: the normal view.

## 2. Feedback and safety
- Floating SnackBars for success/failure; short and clear.
- Confirm destructive actions (delete) with a small dialog; offer **Undo** via SnackBar where possible.
- Buttons show a progress state while working and prevent double taps.
- Keep user input if something fails.

## 3. Motion
- Subtle, fast animations (150-300 ms): page transitions, `AnimatedSwitcher` for state changes, `AnimatedContainer` where helpful.
- No flashy or distracting animation. Respect the system "reduce motion" setting.

## 4. Accessibility
- Minimum touch target 48x48 on Android (40 on Windows).
- Contrast ratio >= 4.5:1 for text.
- `Semantics` labels and tooltips on icon-only buttons.
- Text must scale correctly up to 150-200% with no overflow.
- Never rely on color alone to convey meaning.

## 5. RTL and Arabic support (if the app uses Arabic)
- Use `Directionality`-aware widgets: `EdgeInsetsDirectional`, `AlignmentDirectional`, `start/end` instead of `left/right`.
- Mirror icons that imply direction (back arrows, chevrons).
- Configure `flutter_localizations`, locales, and `Intl` properly. All user-facing strings go through localization, not hardcoded in widgets.
- Numbers, dates, and currency formatted per locale; accept Arabic-Indic digits in numeric fields.
- Make sure the Arabic font renders well and line height is comfortable.

## 6. Performance feel
- `const` constructors wherever possible.
- Avoid rebuilding the whole screen on small state changes; scope state with selectors/consumers.
- Debounce search fields.
- Use `ListView.builder` and image caching.

## Done when
- [ ] Every screen handles loading, empty, error, and content states.
- [ ] Delete flows are confirmed and undoable.
- [ ] Text scale 1.5 and RTL layout both show no breakage.
- [ ] Hardcoded strings moved to localization files.
- [ ] `PROGRESS.md` updated.
