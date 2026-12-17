# Task 9: Make Android and Windows Both Feel Native and Responsive

## Goal
One codebase, two excellent experiences: touch-first on Android, mouse-and-keyboard-first on Windows.

## Responsive structure
1. Define breakpoints in one file: compact (< 600), medium (600-1024), expanded (> 1024). Create a helper (`AppBreakpoints` / `context.isCompact`) and use it everywhere.
2. Navigation:
   - Compact: `NavigationBar` at the bottom (max 5 destinations) or a drawer.
   - Medium: `NavigationRail`.
   - Expanded: extended `NavigationRail` or a permanent side panel.
3. Content width: on wide screens, center content and limit to a readable max width (about 720 for forms, 1100 for lists/dashboards). Do not stretch forms across a full 1920 px window.
4. Master-detail on wide screens where it helps (list on the left, details on the right); on compact it becomes push navigation.
5. Grids: use `SliverGridDelegateWithMaxCrossAxisExtent` so columns adapt automatically.

## Windows-specific polish
- Set a sensible minimum window size (for example 800x600) and a good default size, and a proper window title. Use `window_manager` or native runner configuration if needed.
- Visible, draggable scrollbars; mouse wheel scrolling works smoothly everywhere.
- Hover states and a pointer cursor on clickable items (`InkWell`, `MouseRegion`).
- Full keyboard support: Tab order is logical, Enter submits forms, Esc goes back/closes, Ctrl+S saves forms, Ctrl+N creates a new item where relevant (`Shortcuts` + `Actions`).
- Right-click context menus where useful; tooltips on icon-only buttons.
- Slightly denser spacing and smaller touch targets are acceptable on desktop (min 40 px), while Android keeps min 48 px.
- Verify the app icon, window title, and that text renders crisp (correct DPI scaling).

## Android-specific polish
- Edge-to-edge with correct system bar colors and icon brightness in light and dark.
- System back button and predictive back work correctly (`PopScope`).
- Correct keyboard types, autofill hints, and IME actions on every field.
- Pull-to-refresh on lists where data can refresh.
- Proper `AndroidManifest.xml` labels, app name, and launcher icon.
- Handle different screen densities and notches.

## Done when
- [ ] The app looks intentional at 360 px wide, at a tablet size, and at 1920 px wide.
- [ ] Navigation adapts between bottom bar, rail, and extended rail.
- [ ] Desktop keyboard shortcuts, hover, and scrollbars work.
- [ ] Android back and keyboard behaviors are correct.
- [ ] `PROGRESS.md` updated.
