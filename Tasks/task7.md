# Task 7: Every Add/Edit Form Becomes Its Own Standalone Page

## Goal
Any place where the user enters or changes data (Add or Edit) opens on a **separate full page**, not inline, not in a dialog, not in a bottom sheet.

## Steps
1. Search the whole project for every place that collects input: `TextField`, `TextFormField`, `Form`, `showDialog` with inputs, `showModalBottomSheet` with inputs, inline editing in lists, and inline "add" rows.
2. For each data type (customer, product, invoice, expense, etc.), create:
   - `XFormPage` (one page used for **both** Add and Edit; receives an optional existing item. `null` means Add, non-null means Edit).
   - A named route and navigation with `Navigator.push` / the app's router (`go_router` if already used).
3. Page structure (use the shared widgets):
   - AppBar with a clear title ("Add customer" / "Edit customer") and a back button.
   - Body: a scrollable `Form` with a `GlobalKey<FormState>`, content centered with `maxWidth ~ 600` on wide screens.
   - Fields grouped into short sections with section headers.
   - Bottom area (or sticky bar): one primary **Save** button and one quiet **Cancel** button. On desktop, align them to the end of the form; on mobile, keep Save pinned and reachable above the keyboard.
4. Behavior:
   - Validate on submit and show friendly inline errors; focus the first invalid field.
   - Disable Save and show a small progress indicator while saving; prevent double submission.
   - On success: pop back with the result and show a floating SnackBar confirmation.
   - On failure: stay on the page, keep entered data, show a clear message.
   - Warn before leaving with unsaved changes (`PopScope` + confirm dialog).
   - Edit mode pre-fills controllers from the item; Add mode starts empty (see Task 8).
   - `TextInputAction.next` moves to the next field; the last field uses `done` and submits.
   - Dispose all controllers and focus nodes.
5. Remove the old inline/dialog/bottom-sheet forms after migration. Keep **delete confirmations** as small dialogs (they do not collect data).

## Rules
- One form page per entity, shared by Add and Edit. No duplicated code.
- Pure confirmation dialogs and simple pickers (date/time) are allowed; anything with typed input is a page.

## Done when
- [ ] No input field exists in any dialog, bottom sheet, or inline row.
- [ ] Every Add and Edit flow opens a standalone page and returns to the previous screen correctly.
- [ ] Validation, saving state, and unsaved-changes guard work.
- [ ] `PROGRESS.md` lists every form page created.
