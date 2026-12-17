# Task 4: Fix Layout, Overflow and Spacing Bugs

## Goal
Every screen lays out correctly at every size, with no overflow stripes and no layout exceptions.

## Common problems to find and fix
- `RenderFlex overflowed by N pixels` (Row/Column too wide or tall).
- `Vertical viewport was given unbounded height` (ListView inside Column without `Expanded`/`shrinkWrap`).
- `Incorrect use of ParentDataWidget` (`Expanded`/`Flexible` outside Row/Column/Flex, `Positioned` outside Stack).
- `BoxConstraints forces an infinite width/height`.
- Text clipped or overflowing in narrow widths.
- Keyboard covering the focused input.
- Content hidden behind the status bar, notch, navigation bar, or Windows title bar.

## Steps
1. For each screen, test at: 360x640, 412x915, 600x960 (tablet), 800x600, 1280x720, 1920x1080, plus text scale 1.0 and 1.5, plus portrait and landscape on mobile.
2. Apply the right fixes:
   - Wrap long text with `Expanded`/`Flexible` and set `maxLines` + `overflow: TextOverflow.ellipsis` where appropriate.
   - Use `SingleChildScrollView` or `CustomScrollView`/slivers for screens that can exceed viewport height.
   - Use `LayoutBuilder`, `ConstrainedBox(maxWidth)`, `Wrap`, and `Flexible` for adaptive rows.
   - Use `SafeArea` and `resizeToAvoidBottomInset` properly; scroll the focused field into view.
   - Replace fixed pixel sizes with flexible layouts or theme-based spacing.
3. Replace nested scrollables and `shrinkWrap: true` on large lists with slivers for performance.
4. Make sure lists use `ListView.builder` / `SliverList` for long data.

## Rules
- Never "fix" overflow by shrinking font to unreadable sizes or hiding content.
- No magic numbers: use spacing tokens (defined in Task 5; if not yet created, use a temporary constants file and migrate later).

## Done when
- [ ] No overflow stripes or layout exceptions at any tested size.
- [ ] Keyboard never hides the active input.
- [ ] Nothing is hidden behind system bars.
- [ ] `PROGRESS.md` updated with the list of screens fixed.
