# Task 5: Design System (One Look for the Whole App)

## Goal
A single, calm, modern, and consistent visual language, defined once and used everywhere.

## Steps
1. Create `lib/core/theme/` with:
   - `app_colors.dart`: a soft, low-contrast-noise palette. One primary color, one subtle accent, neutral surfaces, semantic colors (success, warning, error). Build it from `ColorScheme.fromSeed` and fine-tune.
   - `app_spacing.dart`: spacing scale (4, 8, 12, 16, 24, 32, 48) and radius scale (8, 12, 16, 24).
   - `app_text_styles.dart`: a clear type scale using Material 3 text theme. Use an Arabic-friendly font if the app is Arabic (for example Cairo or Tajawal), bundled as an asset so it works offline.
   - `app_theme.dart`: `ThemeData` for **light and dark**, `useMaterial3: true`.
2. Configure component themes globally so screens need no per-widget styling:
   - `AppBarTheme`: flat, no heavy shadow, clean title.
   - `CardTheme`: low elevation, rounded, soft border or tonal surface.
   - `InputDecorationTheme`: filled, rounded, generous padding, clear focus state, faded `hintStyle` (see Task 8).
   - `ElevatedButton/FilledButton/OutlinedButton/TextButton` themes: consistent height (min 48 on mobile), rounded.
   - `DialogTheme`, `BottomSheetTheme`, `SnackBarTheme` (floating), `ListTileTheme`, `DividerTheme`, `NavigationBar/NavigationRail Theme`, `ChipTheme`, `SwitchTheme`.
   - `ScrollbarTheme` visible on Windows.
   - `PageTransitionsTheme` with smooth, subtle transitions for Android and Windows.
3. Create shared reusable widgets in `lib/core/widgets/`: `AppScaffold`, `AppCard`, `SectionHeader`, `PrimaryButton`, `AppTextField`, `EmptyState`, `LoadingView`, `ErrorView`, `ConfirmDialog`.
4. Replace every hardcoded `Color(...)`, `TextStyle(...)`, `EdgeInsets.all(<number>)`, and `BorderRadius.circular(<number>)` in screens with theme/token references.
5. Respect system theme mode (light/dark/system) and persist the user choice if a settings screen exists.

## Rules
- Maximum of **one** primary color and **one** accent. No rainbow UIs.
- Contrast must meet WCAG AA (4.5:1 for body text).
- Shadows: soft and rare. Prefer tonal surfaces and thin borders.

## Done when
- [ ] Light and dark themes both look polished.
- [ ] No hardcoded colors or text styles remain in screens (search `Color(0x`, `Colors.`, `TextStyle(` to verify).
- [ ] Shared widgets exist and are used.
- [ ] `PROGRESS.md` updated.
