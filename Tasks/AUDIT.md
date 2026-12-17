# Project Audit — TERS Factory ERP (Baseline)

## 1. Architecture & Tech Stack
- **SDK**: Flutter `3.38.5` (stable) • Dart `3.10.4`
- **State Management**: `flutter_riverpod` (`^2.6.1`) using `NotifierProvider`, `Provider`, `StreamProvider`
- **Routing**: `go_router` (`^17.5.0`) with `ShellRoute` (`AdaptiveAppShell`)
- **Local Storage**: `drift` (`^2.34.4`) + `sqlite3` (`^3.5.2`) (`ters_factory.sqlite` in WAL mode), `shared_preferences` (`^2.5.5`), `flutter_secure_storage` (`^11.2.0`)
- **Sync / Backup**: Google Drive (`googleapis` `^19.0.0`, `google_sign_in` `^7.2.0`) + local `.zip` snapshots + MySQL `.sql` dump importer
- **Localization**: `flutter_localizations` + `l10n.yaml` (`app_ar.arb`, `app_en.arb`) — currently only 3 keys are localized; the rest of the UI uses hardcoded Arabic strings.
- **Bundled Assets**: `Cairo` font family (`Regular`, `Medium`, `SemiBold`, `Bold`, `ExtraBold`) + `logo.png` / `logo1.png`.

---

## 2. Baseline Diagnostic Outputs

| Check | Result | Notes |
|---|---|---|
| `flutter pub get` | **Pass** | All dependencies resolved. |
| `flutter pub outdated` | **Pass (info)** | 56 packages have newer versions incompatible with current constraints; all resolvable versions are already installed. |
| `flutter analyze` | **Pass (0 issues)** | Ran in 4.1s; 0 errors, 0 warnings, 0 infos. |
| `flutter test` | **Pass (19/19)** | `calculators_test.dart`, `database_and_sync_test.dart`, `app_smoke_test.dart`, `widget_test.dart` all pass. |
| `flutter build apk --debug` | **Pass** | Built `build\app\outputs\flutter-apk\app-debug.apk` (after one transient Maven retry). |
| `flutter build windows --debug` | **Pass** | Built `build\windows\x64\runner\Debug\clothing_factory.exe` in 58.2s. |

---

## 3. Screen & Route Inventory

| Screen Name | File | Route | Purpose |
|---|---|---|---|
| `LoginScreen` | `lib/ui/features/auth/login_screen.dart` | `/login` | Local SQLite user authentication |
| `ForgotPasswordScreen` | `lib/ui/features/auth/forgot_password_screen.dart` | `/forgot-password` | Password reset verified by factory name |
| `HomeDashboardScreen` | `lib/ui/features/dashboard/home_dashboard_screen.dart` | `/home` | Executive KPIs, cash-flow chart, quick links, recent lists |
| `OverallSummaryScreen` | `lib/ui/features/reports/overall_summary_screen.dart` | `/reports/overall` | Combined factories + expenses financial summary & PDF |
| `ExpensesTreasuryScreen` | `lib/ui/features/treasury/expenses_treasury_screen.dart` | `/expenses` | Treasury daily expenses, income & cash wallet notes |
| `ExpensesTreasuryScreen` (Cash mode) | `lib/ui/features/treasury/expenses_treasury_screen.dart` | `/expenses/cash` | Cash wallet notes tab (`initialCashWalletMode: true`) |
| `SuppliersScreen` | `lib/ui/features/suppliers/suppliers_screen.dart` | `/suppliers` | Suppliers directory & advances ledger modal |
| `DebtsScreen` | `lib/ui/features/debts/debts_screen.dart` | `/debts` | Unified factory & supplier receivables/debts |
| `EmployeesScreen` | `lib/ui/features/hr/employees_screen.dart` | `/employees` | Active employees, bulk adjust & deleted archive |
| `AttendanceScreen` | `lib/ui/features/hr/attendance_screen.dart` | `/attendance` | Manual attendance, `.xlsx` import & paid leaves |
| `DeductionRequestsScreen` | `lib/ui/features/hr/attendance_screen.dart` | `/attendance/deduction-requests` | Hourly deduction / permission requests |
| `AttendanceRulesScreen` | `lib/ui/features/hr/attendance_screen.dart` | `/attendance/rules` | Mandatory check-in times configuration |
| `EmployeeAdvancesScreen` | `lib/ui/features/hr/employee_advances_screen.dart` | `/employee-advances` | Worker advances take/repay synced with treasury & payroll |
| `SalariesScreen` | `lib/ui/features/hr/salaries_screen.dart` | `/salaries` | Regular payroll, fixed salary cycles & payout history |
| `WorkerPayReportsScreen` | `lib/ui/features/reports/worker_pay_reports_screen.dart` | `/reports` | Worker payroll with transport allowance & PDF export |
| `FactoriesScreen` | `lib/ui/features/factories/factories_screen.dart` | `/factories` | Sewing factories directory |
| `FactoryDetailsScreen` | `lib/ui/features/factories/factory_details_screen.dart` | `/factories/detail/:id` | Factory ledger (outputs, returns, advances, rewards, diffs) |
| `FactoryQuantitiesScreen` | `lib/ui/features/factories/factories_screen.dart` | `/factories/quantities` | Aggregated item quantities across factories |
| `AllFactoriesReturnsScreen` | `lib/ui/features/factories/factories_screen.dart` | `/factories/returns-all` | Cross-factory return totals summary |
| `FactoryPricesScreen` | `lib/ui/features/factories/factories_screen.dart` | `/factories/prices` | Global item & thread/elastic material prices |
| `MaterialsScreen` | `lib/ui/features/inventory/materials_products_screen.dart` | `/materials` | Raw materials stock & PDF inventory |
| `ProductsScreen` | `lib/ui/features/inventory/materials_products_screen.dart` | `/products` | Finished products catalog |
| `RegularSalesScreen` | `lib/ui/features/sales/regular_sales_screen.dart` | `/sales` | Standard customer invoices & PDF |
| `PrivateSalesScreen` | `lib/ui/features/sales/private_sales_screen.dart` | `/sales/private` | VIP clients, custom price catalogs, special invoices & ledgers |
| `SyncCenterScreen` | `lib/ui/features/sync/sync_center_screen.dart` | `/sync` | Google Drive OAuth & backup/restore center |
| `SettingsScreen` | `lib/ui/features/settings/settings_screen.dart` | `/settings` | General settings, modules, Theme Studio, security, SQL/ZIP |

---

## 4. Errors (Compile, Analyzer, Runtime & Red Screen Risks)

- **[HIGH] Missing global error boundary (`lib/main.dart`)**:
  No `FlutterError.onError`, `PlatformDispatcher.instance.onError`, or custom `ErrorWidget.builder`. Uncaught widget/async exceptions display Flutter's red error screen in debug or crash/blank in release.
- **[HIGH] `FutureBuilder` / `StreamBuilder` missing `hasError` checks and force-unwrapping `snap.data!`**:
  - `home_dashboard_screen.dart:41-44`
  - `debts_screen.dart:44-47`
  - `overall_summary_screen.dart:52-55`
  - `worker_pay_reports_screen.dart:90-91`
  - `factory_details_screen.dart:483-484`
  - Navigating to `/factories/detail/0` or an invalid factory ID calls `.getSingle()` in `ManufacturingRepository.getFactoryLedger` and throws an unhandled `StateError` -> **Red Screen**.
  - All `StreamBuilder` screens silently swallow stream errors (`snap.data ?? const []`) and show empty content while loading.
- **[HIGH] Memory leaks from undisposed `TextEditingController`s in dialog methods (35+ instances)**:
  - `debts_screen.dart:251-252`
  - `factories_screen.dart:29-30,429,494-495`
  - `factory_details_screen.dart:54-58,161-165,253-256,369-370,420-422,895-896,1023,1060-1061`
  - `attendance_screen.dart:565-567`
  - `employees_screen.dart:44-61,253-255`
  - `employee_advances_screen.dart:39-42`
  - `salaries_screen.dart:55-56,153-154`
  - `materials_products_screen.dart:30-35,209-211`
  - `private_sales_screen.dart:39-40,453-455,575-576`
  - `suppliers_screen.dart:33-34,201-204`
  - `expenses_treasury_screen.dart:59-68,183-186`
- **[HIGH] Data corruption when editing amounts `>= 1,000`**:
  - Several edit forms initialize `TextEditingController(text: AppFormatters.formatNumber(existing.amount))`, which formats `1500` as `"1,500"`. Saving parses with `double.tryParse(...)`, which returns `null` for comma-formatted strings and silently rejects or zeroes out the value (`materials_products_screen.dart:32,70`, `expenses_treasury_screen.dart:67,156,184,258`, `employee_advances_screen.dart:40,152`, `employees_screen.dart:50,236`, `suppliers_screen.dart:202,291`, `regular_sales_screen.dart:256,308`, `factory_details_screen.dart:164,245`).
- **[HIGH] `FutureBuilder` recreated on every `build()`**:
  - `HomeDashboardScreen`, `DebtsScreen`, `OverallSummaryScreen`, `WorkerPayReportsScreen`, `FactoryDetailsScreen`, `SalariesScreen`, `FactoryQuantitiesScreen`, `AllFactoriesReturnsScreen`, `FactoryPricesScreen` trigger new DB queries on every rebuild (resize, theme change, typing).
- **[MEDIUM] Missing `try/catch` and `mounted` guards around async DB/file operations**:
  - `factories_screen.dart:65`, `materials_products_screen.dart:67,259`, `suppliers_screen.dart:73,294`, `employees_screen.dart:231,300`, `employee_advances_screen.dart:155`, `attendance_screen.dart:175,186`, `settings_screen.dart:102,114`, `sync_center_screen.dart:341,359`.
- **[MEDIUM] `ExpensesTreasuryScreen` ignores route switch `/expenses` <-> `/expenses/cash`**:
  - Both routes instantiate `ExpensesTreasuryScreen` without distinct keys; GoRouter reuses state, so `initialCashWalletMode` does not switch tabs when already on `/expenses`.
- **[MEDIUM] `DropdownButtonFormField` crash risk if `initialValue` is absent from `items`**:
  - `attendance_screen.dart:74,579`, `employee_advances_screen.dart:54`, `salaries_screen.dart:166`, `private_sales_screen.dart:102,441`.
- **[MEDIUM] `PdfExportService` null-bangs `_regularFont!` / `_boldFont!`** and lacks error handling if font loading or file sharing fails.

---

## 5. Layout (Overflow, Constraints & Responsive Bugs)

- **[HIGH] Mobile system bar / notch overlap (`adaptive_app_shell.dart:406-505`)**:
  - `_TopEnterpriseHeader` has fixed `height: 64` and is not wrapped in `SafeArea(bottom: false)`, causing overlap with the Android status bar/notch.
  - On 360px phones, the header `Row` (menu + title + sync pill + palette + dark mode + F1 help) crowds the title severely.
- **[HIGH] Horizontal `Row` overflows on 360px / 1.5x text scale**:
  - `factory_details_screen.dart:494-553` (header Row with back + title + clear date + print PDF)
  - `factory_details_screen.dart:1013-1108` (Tab 6 Row with 3 buttons — guaranteed `RenderFlex overflowed` on mobile!)
  - `private_sales_screen.dart:437-493` (Row with `SizedBox(width: 260)` dropdown + button)
  - `private_sales_screen.dart:556-692` (`_ClientAccountDialog` header Row)
  - `suppliers_screen.dart:336-405` (`_SupplierDetailsModal` header Row)
  - `debts_screen.dart:361-379` (`_UnifiedDebtDetailDialog` header Row)
  - `factories_screen.dart:484-539` (`FactoryPricesScreen` header Row)
  - `salaries_screen.dart:481-507` (Fixed salary worker header Row)
  - `settings_screen.dart:561-579` (Backup buttons Row at 1.5x scale)
  - `pdf_export_service.dart:287-318` (PDF preview dialog header Row on mobile)
- **[HIGH] Fixed-width containers exceeding 360px mobile viewport**:
  - `employees_screen.dart:204` (`SizedBox(width: 500)` in dialog)
  - `sync_center_screen.dart:267,323` (`width: 520` and `width: 420`)
  - `settings_screen.dart:415,457,510,541` (`width: 440` and `width: 420`)
  - `regular_sales_screen.dart:348,399` and `private_sales_screen.dart:97`
- **[HIGH] Vertical crowding in tabbed screens on 360x640 and 800x600**:
  - `factory_details_screen.dart:486-654`: Header + DateRangeBar + 5 KPI cards + TabBar are placed outside the scrollable `TabBarView`, leaving < 150px for the actual tab content on 640px-tall phones and 600px-tall Windows windows!
  - `expenses_treasury_screen.dart:352-462`: `DateRangeBar` + 4 action buttons + 4 KPI cards + `TabBar` sit above `TabBarView`, overflowing vertically or leaving almost zero height on small phones/windows!
- **[MEDIUM] Breakpoints & Navigation Adaptation**:
  - `adaptive_app_shell.dart` uses `< 680` for mobile and `>= 1024` for desktop, missing a medium `NavigationRail` (`600-1024`) and an `AppBreakpoints` helper.
  - Desktop `Windows` runner (`windows/runner/main.cpp`) sets window title `"clothing_factory"` and has no minimum window size (`800x600`).
  - No global visible `Scrollbar` / `ScrollbarTheme` for desktop lists/tables.

---

## 6. Forms (Inline / Dialog vs Standalone Page)

All Add/Edit data entry flows currently live inside `AlertDialog` / `Dialog` modals rather than standalone pages:

1. `FactoriesScreen`: Add/Edit Factory dialog (`factories_screen.dart:28`)
2. `FactoryPricesScreen`: Edit Material Price dialog (`factories_screen.dart:432`), Add Global Item Price dialog (`factories_screen.dart:496`)
3. `FactoryDetailsScreen`: Add/Edit Output (`:53`), Add/Edit Return (`:160`), Add Advance (`:250`), Add Reward/Discount (`:368`), Calculate Difference (`:419`), Add Cash Advance (`:899`), Add Factory Note (`:1024`), Add Specific Item Price (`:1062`)
4. `SuppliersScreen`: Add/Edit Supplier (`:32`), Supplier Ledger modal (`:81`), Add/Edit Supplier Advance (`:200`)
5. `DebtsScreen`: Unified Debt Ledger modal (`:27`), Add Movement (`:250`)
6. `EmployeesScreen`: Add/Edit Employee (`:43`), Bulk Adjust (`:251`)
7. `AttendanceScreen`: Add/Edit Attendance (`:48`), Paid Leave (`:236`)
8. `DeductionRequestsScreen`: Add/Edit Deduction Request (`:560`)
9. `EmployeeAdvancesScreen`: Add/Edit Employee Advance (`:27`)
10. `SalariesScreen`: Add Bonus/Deduction (`:47`), Enroll Fixed Salary (`:147`)
11. `MaterialsScreen`: Add/Edit Raw Material (`:29`)
12. `ProductsScreen`: Add/Edit Product (`:208`)
13. `RegularSalesScreen`: Client Invoice Editor modal (`:225`)
14. `PrivateSalesScreen`: Add/Edit Special Client (`:38`), Create Special Invoice (`:75`), Add Special Price (`:456`), Client Account Ledger modal (`:522`), Add Payment/Old Balance (`:579`)
15. `ExpensesTreasuryScreen`: Add/Edit Expense & Cash Note (`:55`), Add/Edit Income (`:182`)

---

## 7. Inputs (Real `0` / Prefilled Defaults)

- **[HIGH]** `employees_screen.dart:50` — `salaryCtrl` prefilled with `'0'` in Add mode.
- **[HIGH]** `employees_screen.dart:60` — `transportCtrl` prefilled with `'0'` in Add mode.
- **[HIGH]** `employees_screen.dart:253-255` — Bulk adjust controllers (`salaryDeltaCtrl`, `hoursDeltaCtrl`, `overtimeDeltaCtrl`) prefilled with `'0'`.
- **[HIGH]** `materials_products_screen.dart:210` — `qtyCtrl` prefilled with `'0'` in Add mode.
- **[HIGH]** `regular_sales_screen.dart:256,260` — `_discountCtrl`, `_addCtrl` prefilled with `'0'` in Add mode.
- **[HIGH]** `regular_sales_screen.dart:409,418,428,438` — Line item `sacks`, `sackDozens`, `pieces`, `unitPrice` prefilled with `'0'` / `'0.0'`.
- **[HIGH]** `private_sales_screen.dart:177` — `unitPrice` prefilled with `'0.0'`.
- **[MEDIUM]** `employees_screen.dart:47` (`workingHours: '8'`), `materials_products_screen.dart:34` (`unit: 'كيلو'`), `attendance_screen.dart:565-566` (`12:00`, `14:00`), `factories_screen.dart:430` (`'0'` when global price is 0).
- **[MEDIUM]** Missing global faded `hintStyle` in `InputDecorationTheme`, and no shared `AppTextField` / `AppNumberField` / `parseNumber` supporting Arabic-Indic digits (`٠-٩`).

---

## 8. Style (Hardcoded Colors, Fonts, Spacing, Radii)

- **[HIGH]** No unified design system files (`app_colors.dart`, `app_spacing.dart`, `app_text_styles.dart`, `app_theme.dart`) or core UI primitives (`AppScaffold`, `AppCard`, `SectionHeader`, `PrimaryButton`, `AppTextField`, `EmptyState`, `LoadingView`, `ErrorView`, `ConfirmDialog`).
- **[HIGH]** Across feature & shell UI files (excluding `theme_presets.dart`):
  - **136** hardcoded `EdgeInsets` calls
  - **59** hardcoded `TextStyle(...)` calls
  - **18** hardcoded `BorderRadius` calls
  - Direct `Colors.*` usages (`Colors.white`, `Colors.red`, `Colors.redAccent`, `Colors.grey`, `Colors.blue`, `Colors.black`) in `adaptive_app_shell.dart`, `regular_sales_screen.dart`, `custom_theme_studio.dart`, `login_screen.dart`, `sync_center_screen.dart`, `app_dialogs.dart`.
- **[MEDIUM]** `AppThemeBuilder` lacks global `DialogTheme`, `BottomSheetTheme`, `SnackBarTheme`, `ListTileTheme`, `NavigationBarTheme`, `NavigationRailTheme`, `ChipTheme`, `SwitchTheme`, `ScrollbarTheme`, `PageTransitionsTheme`, and `ElevatedButton`/`TextButton` themes.

---

## 9. Clutter & UX Gaps

- **[HIGH]** **Crowded toolbars & multiple competing primary buttons**:
  - `ExpensesTreasuryScreen` displays 4 colored buttons in `DateRangeBar` + 4 KPI cards + 3 tabs.
  - `HomeDashboardScreen` displays period switcher + cloud chip + refresh + 4 KPI cards + 6 quick buttons + chart + 3 lists on one scroll.
  - `FactoryDetailsScreen` puts 5 KPI cards + date bar + 6 tabs above content.
  - `EmployeesScreen`, `AttendanceScreen`, `FactoriesScreen`, `EmployeeAdvancesScreen`, `DebtsScreen` pack multiple `SegmentedButton`s and multiple action buttons into one toolbar card, and cram 3+ action icons into every table row.
- **[MEDIUM]** **Missing 4-state handling** (`Loading`, `Empty`, `Error`, `Content`) on most screens.
- **[MEDIUM]** **Delete actions lack Undo SnackBars**; forms lack unsaved-changes (`PopScope`) warnings and loading/double-submit locks.
- **[MEDIUM]** **RTL & Localization**: Hardcoded `EdgeInsets.only(...)` / `Alignment` in places instead of `EdgeInsetsDirectional`, non-mirrored `Icons.arrow_back` / `Icons.chevron_left` assumptions, and almost all user-facing strings hardcoded instead of `AppLocalizations` (`app_ar.arb` / `app_en.arb`).
