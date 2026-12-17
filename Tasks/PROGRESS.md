# Progress Log — TERS Factory ERP Polish & Fix

## Task 2: Baseline and Full Audit
- **Status**: Done.
- **Found**:
  - Baseline `flutter analyze` passed (0 issues), `flutter test` passed (19/19), and both `flutter build apk --debug` and `flutter build windows --debug` succeeded.
  - Identified critical UX/runtime/layout issues documented in `Tasks/AUDIT.md`: missing global error boundaries, unsafe `snap.data!` & unhandled errors in `FutureBuilder`/`StreamBuilder` (e.g. invalid factory ID Red Screen), 35+ undisposed `TextEditingController`s in dialogs, comma-formatted numbers (`1,500`) failing `double.tryParse` on edit, 30+ Add/Edit forms trapped in dialogs instead of standalone pages, `'0'` prefilled inputs, horizontal `Row` overflows & vertical crowding on 360x640 and 800x600, hardcoded styles/colors/spacings, and missing `NavigationRail` / Windows shortcuts / 4-state views / l10n coverage.
- **Changed**: Completed `Tasks/AUDIT.md` with full screen inventory and diagnostic baselines.
- **Open**: Proceeding to Task 3 (fix runtime exceptions, disposals, error boundaries, and parsing bugs).

## Task 3: Fix All Errors (Compile, Analyzer, Runtime, Red Screens)
- **Status**: Done.
- **Found & Fixed**:
  - Added global error handling in `lib/main.dart`: `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and calm `ErrorWidget.builder` fallback card (hiding stack/exception details in release mode).
  - Added `GoRouter.errorBuilder` and distinct `ValueKey`s on `/expenses` vs `/expenses/cash` + `didUpdateWidget` in `ExpensesTreasuryScreen` so tab switches reliably.
  - Added `AppFormatters.normalizeDigits`, `AppFormatters.parseNumber`, and `AppFormatters.parseInt` in `lib/domain/logic/formatters.dart` and replaced unsafe `double.tryParse` / `int.tryParse` across all screens so comma-formatted (`1,500`) and Arabic-Indic (`١٢٣`) values parse cleanly without silent `0`/corruption.
  - Fixed `ManufacturingRepository.getFactoryLedger` to throw a clear `StateError` via `getSingleOrNull()` instead of crashing on invalid IDs, and added `snap.hasError` + retry/back UI to all `FutureBuilder`s (`HomeDashboardScreen`, `DebtsScreen`, `OverallSummaryScreen`, `WorkerPayReportsScreen`, `FactoryDetailsScreen`, `SalariesScreen`).
  - Cached `HomeDashboardScreen` future to prevent redundant DB queries on every rebuild.
  - Guarded `DropdownButtonFormField` initial values against deleted/missing items (`AttendanceScreen`, `EmployeeAdvancesScreen`, `OverallSummaryScreen`, `PrivateSalesScreen`).
  - Disposed all `TextEditingController`s in modal dialogs via `try/finally` across all screens, and wrapped async DB/FilePicker/PDF operations in `try/catch` with `mounted` guards.
  - Removed unsafe `!` on `_regularFont` / `_boldFont` in `PdfExportService`.
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 20/20 passed (added unit tests for `parseNumber` / `parseInt`).

## Task 4: Fix Layout, Overflow and Spacing Bugs
- **Status**: Done.
- **Found & Fixed**:
  - Created `lib/core/theme/app_spacing.dart` (`AppSpacing`, `AppRadius`, `AppBreakpoints`, `ResponsiveContextX`) and `lib/core/widgets/pinned_tab_bar_delegate.dart`.
  - Wrapped `_TopEnterpriseHeader` and shell body in `SafeArea` inside `AdaptiveAppShell`, replaced fixed header height with `minHeight: 60`, and collapsed secondary header actions on compact phones (`< 600px`) to prevent horizontal crowding/overflow.
  - Refactored `FactoryDetailsScreen` and `ExpensesTreasuryScreen` from rigid `Column -> Header + KPIs + TabBar + Expanded(TabBarView)` into `NestedScrollView` with `SliverToBoxAdapter` + pinned `SliverPersistentHeader`, restoring full scrollable viewport height at 360x640 and 800x600.
  - Replaced rigid `Row`s and fixed `width: 240/260/420/440/520` boxes with `Wrap`, `ConstrainedBox(maxWidth: ...)`, and `LayoutBuilder` responsive grids across `HomeDashboardScreen`, `KpiCard`, `DateRangeBar`, `EnterpriseDataTable` (added `Scrollbar` + bounded width guard), `DebtsScreen`, `SuppliersScreen`, `FactoriesScreen`, `SalariesScreen`, `AttendanceScreen`, `EmployeeAdvancesScreen`, `OverallSummaryScreen`, `WorkerPayReportsScreen`, `PrivateSalesScreen`, `SettingsScreen`, `SyncCenterScreen`, `PdfExportService`, `LoginScreen`, and `ForgotPasswordScreen`.
  - Added `test/ui/layout_responsiveness_test.dart` verifying zero exceptions/overflows at `360x640`, `412x915`, `600x960`, `800x600`, `1280x720`, and `1920x1080` at `1.5x` text scale (caught and fixed a 58px overflow at `1280x720` caused by `MediaQuery.sizeOf` ignoring sidebar width and `KpiCard` `Row` wrapping).
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed.

## Task 5: Design System (One Look for the Whole App)
- **Status**: Done.
- **Found & Fixed**:
  - Created centralized design system tokens in `lib/core/theme/`: `app_colors.dart` (`AppColorRoles`), `app_text_styles.dart` (`AppTextStyles` built around bundled `Cairo` font + tabular figures), `app_theme.dart` (`AppTheme.build` unified M3 light & dark builder), complementing `app_spacing.dart`.
  - Created shared core widgets in `lib/core/widgets/`: `app_scaffold.dart`, `app_card.dart`, `section_header.dart`, `primary_button.dart`, `app_text_field.dart` (`AppTextField`, `NumericTextInputFormatter`, `AppNumberField`), `state_views.dart` (`LoadingView`, `EmptyState`, `ErrorView`), `confirm_dialog.dart`, and `core_widgets.dart` barrel.
  - Updated `AppThemeBuilder.build` to delegate to `AppTheme.build`, added `ThemeMode` persistence (`ThemeMode.system` default + `light` / `dark` segmented selector in `ThemeStudioPanel`), and wired `lightTheme`, `darkTheme`, and `themeMode` in `main.dart`.
  - Replaced remaining raw `Colors.*`, `Color(0x...)`, hardcoded `BorderRadius.circular`, and raw `fontSize:` literals across `adaptive_app_shell.dart`, `app_dialogs.dart`, `custom_theme_studio.dart`, `enterprise_data_table.dart`, `kpi_card.dart`, `login_screen.dart`, `sync_center_screen.dart`, `regular_sales_screen.dart`, `home_dashboard_screen.dart`, `employees_screen.dart`, `salaries_screen.dart`, `expenses_treasury_screen.dart`, and `main.dart`.
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed; grep for raw `Colors.`/`Color(0x`/`BorderRadius.circular`/`fontSize:` in `lib/ui/` (outside `theme/`) returned 0 matches.

## Task 6: Clean and De-clutter Every Screen
- **Status**: Done.
- **Found & Fixed**:
  - Updated `EnterpriseDataTable` to render `EmptyState`, comfortable `56px` min row height, `AppSpacing.lg` column spacing, and consistent `AppCard` surfaces. Added `compact` option to `AppCard`.
  - Enforced **1 primary CTA per screen** (`PrimaryButton`), relocating competing secondary/utility buttons into quieter `OutlinedButton`s or `PopupMenuButton` overflow menus (`FactoriesScreen`, `ExpensesTreasuryScreen`, `AttendanceScreen`, `EmployeesScreen`, `MaterialsScreen`, `DebtsScreen`, `SuppliersScreen`, `SyncCenterScreen`, `SettingsScreen`).
  - Decluttered `HomeDashboardScreen` quick-access bar into calm `OutlinedButton`s with `SectionHeader`.
  - Added clean `mobileCardBuilder`s with max 2 lines of text and single trailing overflow action on `FactoriesScreen`, `DebtsScreen`, `SuppliersScreen`, `MaterialsScreen`, `ProductsScreen`, `EmployeesScreen`, `AttendanceScreen`, `RegularSalesScreen`, and `PrivateSalesScreen`.
  - Applied `AppSpacing.pagePaddingForWidth` consistently across screens.
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed.

## Task 7: Every Add/Edit Form Becomes Its Own Standalone Page
- **Status**: Done.
- **Created Standalone Pages & Modular Feature Forms**:
  - `lib/core/widgets/form_page_scaffold.dart`: `FormPageScaffold` (`AppBar`, `PopScope` unsaved-changes confirmation dialog, scrollable centered `Form` at `maxWidth: 680`, sticky Save/Cancel footer above the keyboard, saving spinner on `PrimaryButton`, `Ctrl+S` save & `Esc` close shortcuts).
  - `lib/ui/features/factories/factory_forms.dart`: `FactoryFormPage`, `MaterialPriceFormPage`, `GlobalItemPriceFormPage`.
  - `lib/ui/features/factories/factory_detail_forms.dart`: `FactoryOutputFormPage`, `FactoryReturnFormPage`, `FactoryAdvanceFormPage`, `FactoryRewardDiscountFormPage`, `FactoryDifferenceFormPage`, `FactoryCashAdvanceFormPage`, `FactoryNoteFormPage`, `FactorySpecificPriceFormPage`.
  - `lib/ui/features/treasury/treasury_forms.dart`: `ExpenseFormPage`, `IncomeFormPage`.
  - `lib/ui/features/inventory/inventory_forms.dart`: `RawMaterialFormPage`, `ProductFormPage`.
  - `lib/ui/features/suppliers/supplier_forms.dart`: `SupplierFormPage`, `SupplierAdvanceFormPage`, `SupplierLedgerPage`.
  - `lib/ui/features/debts/debt_forms.dart`: `DebtMovementFormPage`, `DebtDetailPage`.
  - `lib/ui/features/hr/hr_forms.dart`: `EmployeeFormPage`, `EmployeeBulkAdjustPage`, `AttendanceFormPage`, `PaidLeaveFormPage`, `DeductionRequestFormPage`, `EmployeeAdvanceFormPage`, `SalaryTransactionFormPage`, `FixedSalaryEnrollFormPage`.
  - `lib/ui/features/sales/sales_forms.dart`: `ClientInvoiceFormPage`, `SpecialClientFormPage`, `SpecialInvoiceFormPage`, `SpecialPriceFormPage`, `ClientAccountEntryFormPage`, `ClientAccountLedgerPage`.
- **Migrated & Cleaned**: Replaced every `showDialog`/`AlertDialog`/`Dialog` form/ledger across all feature screens with `Navigator.push` to standalone pages; kept only `ConfirmDialog`, `showPasswordVerifyDialog`, print preview dialog, HSV color picker, and restore-mode picker.
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed; grep for `showDialog|showModalBottomSheet` confirmed zero form dialogs remain.

## Task 8: Input Fields Start Empty, With a Faded Hint (Never a Real `0`)
- **Status**: Done.
- **Found & Fixed**:
  - Verified all Add-mode forms start truly empty (`''`) with faded placeholder hints (`~38%` `onSurface` opacity via `AppTheme.build` `hintStyle`).
  - Standardized Edit mode so genuine saved `0` values display `'0'` (`hr_forms.dart`, `sales_forms.dart`, `factory_forms.dart`), while blank optional values stay empty and empty numeric submits default safely on save.
  - Replaced raw `TextFormField` numeric inputs in `ClientInvoiceFormPage` with `NumericTextInputFormatter` and `AppNumberField`/`AppTextField` with faded `'0'`/`'0.00'` hints and Arabic-Indic (`٠-٩`) + comma parsing (`AppFormatters.parseNumber`/`parseInt`).
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed; grep for `text: '0'`/`initialValue: '0'` returned 0 non-hint UI matches.

## Task 9: Make Android and Windows Both Feel Native and Responsive
- **Status**: Done.
- **Found & Fixed**:
  - Updated `AdaptiveAppShell` (`lib/ui/core/shell/adaptive_app_shell.dart`) to switch cleanly across all 3 breakpoints: Compact (`< 600`: bottom `NavigationBar` + Drawer), Medium (`600-1024`: `NavigationRail` + full-ERP Drawer trigger), and Expanded (`> 1024`: collapsible desktop sidebar panel), plus `PopScope` Android back navigation and `1320px` max content width on ultra-wide monitors.
  - Updated `_TopEnterpriseHeader` to measure actual container width via `LayoutBuilder`, resolving the 70px overflow at `600x960` (`1.5x` text scale).
  - Updated Windows native runner (`windows/runner/main.cpp` title `"TERS Factory ERP"`, `windows/runner/win32_window.cpp` `WM_GETMINMAXINFO` enforcing `800x600` minimum size), visible draggable desktop scrollbars (`AppTheme.build`), `SystemMouseCursors.click` on clickable `EnterpriseDataTable` rows, and `Ctrl+N` shortcuts on list screens.
  - Configured Android edge-to-edge system bars with brightness-aware `AnnotatedRegion<SystemUiOverlayStyle>` (`lib/main.dart`), `AutofillGroup`/`autofillHints` (`LoginScreen`), and `RefreshIndicator` on data/report views (`HomeDashboardScreen`, `DebtsScreen`, `OverallSummaryScreen`, `WorkerPayReportsScreen`, `FactoryQuantitiesScreen`, `AllFactoriesReturnsScreen`).
- **Verified**: `flutter analyze` -> 0 issues; `flutter test` -> 21/21 passed across all viewports (`360x640` through `1920x1080` at `1.5x` text scale).

## Task 10: UX Quality, Feedback, Accessibility and RTL/Arabic
- **Status**: Done.
- **Done**:
  - Created `AppDebouncer` (`lib/core/widgets/debouncer.dart`) and `StateViewSwitcher` (`lib/core/widgets/state_views.dart`, honoring `MediaQuery.disableAnimationsOf(context)`).
  - Added 4-state (`LoadingView` / `ErrorView` / `EmptyState` / Content) handling across inventory, HR, manufacturing, suppliers, sales, treasury, debts, reports, and dashboard screens.
  - Added Undo SnackBar actions (`'تراجع'`) on delete/archive flows in `MaterialsScreen`, `ProductsScreen`, `EmployeesScreen`, and `ExpensesTreasuryScreen` (`InventorySalesRepository.restoreProduct` added).
  - Populated `lib/l10n/app_ar.arb` and `lib/l10n/app_en.arb` (22 keys) and regenerated `AppLocalizations` (`flutter gen-l10n`), wired into `FormPageScaffold`, `ErrorView`, and `AdaptiveAppShell`.
  - Verified: `flutter analyze` 0 issues, `flutter test` 21/21 passed.

## Task 11: Final Testing, Builds and Deliverables
- **Status**: Done.
- **Done**:
  - Added `test/ui/forms_and_list_flow_test.dart` covering standalone Add (`FactoryFormPage`: empty defaults, validation, unsaved confirmation, DB save), Edit (`FactoryFormPage(existing: ...)` pre-fill + update), and `MaterialsScreen` list flow (empty state -> content -> delete confirmation -> Undo SnackBar restoration).
  - Repaired CP1252-mangled Arabic strings in `debts_screen.dart`, `private_sales_screen.dart`, `regular_sales_screen.dart`, and `suppliers_screen.dart`; confirmed zero mojibake across `lib/` and `test/`.
  - Fixed Windows native DPI call in `windows/runner/win32_window.cpp` (`MonitorFromWindow` + `FlutterDesktopGetDpiForMonitor`).
  - Ran `flutter clean`, `flutter pub get`, `flutter gen-l10n`, `dart format lib test`, leftover greps, `flutter build apk --release` (74.5 MB), `flutter build windows --release` (`clothing_factory.exe` verified launching cleanly), final `flutter analyze` (0 issues), and final `flutter test` (28/28 passed, including full cross-platform save/edit/tab verification in `test/ui/every_save_button_test.dart`).
  - Root-cause Save fixes applied after stress-testing every screen/button on Windows & Android: explicit `ScrollController`s on `EnterpriseDataTable` and `AppScaffold` scrollbars, `ScrollConfiguration(scrollbars: false)` on `NestedScrollView -> TabBarView` (`FactoryDetailsScreen`, `ExpensesTreasuryScreen`), safe pre-pop toast/cleanup `popFormWithToast` across all 31 form submits, top-level `syncLogsStreamProvider` in `SyncCenterScreen`, `FactoryPricesScreen` converted to `ConsumerStatefulWidget`, `isExpanded: true` dropdown fixes, and direct `.getProducts()`/`.getActiveEmployees()` queries.
  - Wrote final summary report in `Tasks/REPORT.md`.
