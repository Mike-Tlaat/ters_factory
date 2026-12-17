# Master Task: Full Audit, Fix and Polish of the Flutter App

You are a senior Flutter engineer and UI/UX designer. Your job is to take this Flutter application from a broken, cluttered state to a clean, stable, beautiful, comfortable-to-use product on **Android** and **Windows**.

## Context (symptoms reported by the owner)
- Many compile/analyzer errors and runtime exceptions.
- Red error screens in several places.
- Layout is wrong in many screens (overflow, bad spacing, crowded).
- Add/Edit data entry is inconsistent.
- Numeric/text inputs show real values like `0` that the user must delete before typing.
- The owner wants the **highest standard of user comfort and visual beauty**, and **no visual clutter at all**.

## How to work
1. Read this file fully, then execute the task files **in order**: `task2.md` -> `task3.md` -> ... -> `task11.md`.
2. Each task file is self-contained: goal, steps, rules, and a "Done when" checklist. Do not move to the next task until the current one's checklist is fully satisfied.
3. After every task, run `flutter analyze` and make sure you did not introduce new problems.
4. Keep a running log in `Tasks/PROGRESS.md`: for each task write what you found, what you changed, and what is still open.
5. Do not delete features. Do not change business logic or data models unless a bug requires it, and when you do, say so in `PROGRESS.md`.
6. Prefer small, reviewable changes. Reuse shared widgets instead of copy-pasting.

## Task index
| File | Purpose |
|---|---|
| task.md | This master file |
| task2.md | Project baseline and full audit (inventory of every problem) |
| task3.md | Fix all compile, analyzer and runtime errors (red screens) |
| task4.md | Fix all layout, overflow and spacing bugs |
| task5.md | Build a single design system (theme, colors, type, spacing) |
| task6.md | Clean and de-clutter every screen |
| task7.md | Convert every add/edit form into its own standalone page |
| task8.md | Input fields: empty with faded hint, never real `0` |
| task9.md | Make Android and Windows both feel native and responsive |
| task10.md | UX quality: states, feedback, accessibility, RTL/Arabic |
| task11.md | Final verification, builds and report |

## Global rules (apply to ALL tasks)
- Zero analyzer errors and zero warnings at the end. Infos only if justified.
- No hardcoded colors, font sizes, paddings or radii inside screens. Everything comes from the theme / design tokens.
- No screen may show a red error screen or yellow-black overflow stripes at any window size.
- Whitespace is a feature: generous padding, clear grouping, one primary action per screen.
- Every screen must work on a small phone (360x640), a large phone, a tablet, and a Windows window from 800x600 up to full HD and beyond.
- Keep code null-safe, formatted with `dart format`, and free of dead code and unused imports.

## Final deliverable
All tasks completed, `Tasks/PROGRESS.md` filled in, app builds and runs on Android and Windows with no errors.
