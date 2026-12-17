# Task 8: Input Fields Start Empty, With a Faded Hint (Never a Real `0`)

## Problem
Some fields show a real value such as `0` or a default text. The user has to delete it before typing. This is annoying and must be fixed everywhere.

## Required behavior
- In **Add** mode, every text and number field starts **truly empty** (controller text is `''`).
- Where a number like `0` makes sense as an example/default, show it only as a **faded placeholder (hint)**, not as real text. When the user starts typing, it disappears instantly with no deletion needed.
- In **Edit** mode, fields are pre-filled with the item's real saved values. If a saved numeric value is genuinely `0`, show `0` as real text; but if the field was never filled, show it empty.
- On save, an empty numeric field is treated as `0` (or null) **in the data layer**, not in the UI.

## Steps
1. Search for and remove: `initialValue: '0'`, `TextEditingController(text: '0')`, `controller.text = '0'`, `text: 0.toString()`, `text: '0.0'`, and any default non-empty text used just as an example.
2. Replace with `hintText` examples and a faded style. In the theme (`InputDecorationTheme`) define:
   - `hintStyle` using `onSurface` at ~35-40% opacity so the hint is clearly lighter than real input.
   - Real input text uses full-contrast `onSurface`.
3. Create one shared `AppTextField` (and `AppNumberField`) used everywhere:
   - Parameters: `label`, `hint`, `controller`, `validator`, `keyboardType`, `textInputAction`, `suffix`/`prefix`, `maxLength`, `enabled`.
   - `AppNumberField`: `keyboardType: TextInputType.numberWithOptions(decimal: true)`, input formatters to accept only digits and one decimal separator, optional prefix/suffix (currency, unit), hint like `0` or `0.00`.
   - Label above or floating; hint visible only when the field is empty and focused (or always when empty, as chosen consistently app-wide).
4. Numbers parsing helper: `double? parseNumber(String)` that handles empty, spaces, commas, and Arabic-Indic digits (convert before parsing). Empty -> `null`/`0` handled in one place.
5. Select-all on focus is **not** needed because fields start empty; do not add hacks.
6. Search and fix other prefilled defaults: dropdowns showing a fake first item as if selected (use a hint like "Select...") and date fields (show hint "Select date" instead of today's date unless a default is required by the business logic).

## Rules
- The hint must never be mistaken for real data. Its color must be clearly faded in both light and dark themes.
- Do not break validation: empty required fields must still show an error on submit.

## Done when
- [ ] Open every Add form: all fields are empty with faded hints, nothing to delete.
- [ ] Open every Edit form: real values are shown correctly.
- [ ] A grep for `text: '0'`, `initialValue: '0'` and similar returns nothing in UI code.
- [ ] Saving with empty numeric fields works and stores the right default.
- [ ] `PROGRESS.md` updated.
