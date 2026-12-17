# Task 6: Clean and De-clutter Every Screen

## Goal
Every screen feels calm and spacious. The owner said: **no crowding, ever**.

## Principles to apply on every screen
1. **One purpose, one primary action** per screen. Secondary actions are visually quieter (text/outlined buttons or in an overflow menu).
2. **Less on screen**: show only what the user needs now. Move rarely used actions into menus, bottom sheets, or detail pages. Use progressive disclosure.
3. **Whitespace**: use at least 16 px page padding on mobile and 24-32 px on desktop; 24 px between sections; 8-12 px between related items.
4. **Grouping**: related information inside one card or one section with a short title. Avoid more than ~3 visual groups above the fold.
5. **Hierarchy**: one clear title, muted secondary text, no more than 2-3 font weights per screen.
6. **Reduce noise**: remove redundant borders, dividers, icons, badges, and decorative elements. Do not put an icon on everything.
7. **Lists**: comfortable row height (min 56 px), at most 2 lines of text per item, trailing actions limited to one.
8. **Tables/dense data on Windows**: use a clean data table with generous row height, sticky header, and no vertical grid lines; on mobile show the same data as cards.
9. **Text**: short labels, sentence case, no ALL CAPS shouting, no long paragraphs.
10. **Alignment**: everything aligns to a consistent grid; avoid mixed alignments.

## Steps
1. Go through each screen from `Tasks/AUDIT.md` one by one.
2. For each: remove clutter, regroup content, apply spacing tokens, use the shared widgets from Task 5.
3. Replace crowded button rows with one primary button plus a menu.
4. Replace big cluttered headers with a simple AppBar or a large collapsing title.
5. Add a clean empty state for every list/screen that can be empty.

## Rules
- Do not remove functionality; relocate it if it clutters.
- Compare each screen before and after (screenshot if possible) and keep a short note in `PROGRESS.md`.

## Done when
- [ ] Every screen passes the squint test: the primary action and title are obvious within one second.
- [ ] No screen has more than one filled primary button visible.
- [ ] Spacing is consistent everywhere and comes from tokens.
- [ ] `PROGRESS.md` updated.
