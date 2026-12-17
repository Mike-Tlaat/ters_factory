import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/main.dart';

class _TestMemoryDbController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  for (final platform in const [TargetPlatform.windows, TargetPlatform.android]) {
    testWidgets(
      'Full TersFactoryApp ($platform): test every module navigation, Add/Edit/Save, tabs, and actions',
      (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        WidgetController.hitTestWarningShouldBeFatal = true;
        addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

        tester.view.physicalSize = const Size(1440, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              databaseProvider.overrideWith(_TestMemoryDbController.new),
            ],
            child: const TersFactoryApp(),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> clearSnackBarsAndSettle() async {
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
        }

        Future<void> tapSidebar(String label) async {
          final finder = find.text(label);
          await tester.ensureVisible(finder.first);
          await tester.pumpAndSettle();
          await tester.tap(finder.first);
          await tester.pumpAndSettle();
        }

        Future<void> tapButton(String label) async {
          final finder = find.text(label);
          await tester.ensureVisible(finder.last);
          await tester.pumpAndSettle();
          await tester.tap(finder.last);
          await tester.pumpAndSettle();
        }

        // Login
        final loginFields = find.byType(TextFormField);
        await tester.enterText(loginFields.at(0), '1');
        await tester.enterText(loginFields.at(1), '1');
        await tester.tap(find.text('تسجيل الدخول').last);
        await tester.pumpAndSettle();

        // Header controls: Dark/Light toggle & Help Drawer
        await tester.tap(find.byTooltip('الوضع الليلي'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('الوضع النهاري'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('مساعدة سريعة (F1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pumpAndSettle();

        // 1. MaterialsScreen -> Add -> Save -> Edit -> Save
        await tapSidebar('الخامات والمخزن');
        await tapButton('إضافة خامة');
        var formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'قماش تجربة');
        await tester.enterText(formFields.at(1), '50');
        await tester.enterText(formFields.at(2), 'كيلو');
        await tapButton('حفظ');
        expect(find.text('إضافة خامة للمخزن'), findsNothing);
        expect(find.text('قماش تجربة'), findsWidgets);
        await clearSnackBarsAndSettle();

        // Edit RawMaterial
        await tester.tap(find.byTooltip('خيارات').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('تعديل').last);
        await tester.pumpAndSettle();
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'قماش معدل');
        await tapButton('حفظ');
        expect(find.text('قماش معدل'), findsWidgets);
        await clearSnackBarsAndSettle();

        // 2. ProductsScreen -> Add -> Save
        await tapSidebar('المنتجات الجاهزة');
        await tapButton('إضافة منتج');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'تيشيرت قطن');
        await tester.enterText(formFields.at(2), '20');
        await tapButton('حفظ');
        expect(find.text('إضافة منتج جديد'), findsNothing);
        expect(find.text('تيشيرت قطن'), findsWidgets);
        await clearSnackBarsAndSettle();

        // 3. FactoriesScreen -> Add -> Save -> Open FactoryDetails -> Save across tabs
        await tapSidebar('مصانع الخياطة');
        await tapButton('إضافة مصنع');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'مصنع الأمل');
        await tapButton('حفظ');
        expect(find.text('إضافة مصنع جديد'), findsNothing);
        expect(find.text('مصنع الأمل'), findsWidgets);
        await clearSnackBarsAndSettle();

        // Open FactoryDetails by tapping factory row
        await tester.tap(find.text('مصنع الأمل').first);
        await tester.pumpAndSettle();

        // Tab 1: Outputs
        await tapButton('تسجيل خوارج جديدة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'هودي شتوي');
        await tester.enterText(formFields.at(1), '40');
        await tapButton('حفظ');
        expect(find.text('هودي شتوي'), findsWidgets);
        await clearSnackBarsAndSettle();

        // Tab 2: Returns
        await tapButton('الراجع (0)');
        await tapButton('تسجيل راجع مستلم');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'هودي شتوي');
        await tester.enterText(formFields.at(1), '35');
        await tester.enterText(formFields.at(2), '25');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // Tab 4: Rewards & Discounts
        await tapButton('المكافآت والخصومات (0)');
        await tapButton('إضافة مكافأة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '150');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // Tab 5: Cash Advances
        await tapButton('سلف الخزينة (0)');
        await tapButton('إضافة سلفة خزينة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '500');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // Tab 6: Differences & Notes & Specific Prices -> Add Note
        await tapButton('فروق وملاحظات وأسعار (0)');
        await tapButton('إضافة ملاحظة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'ملاحظة فحص الجودة');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // 4. FactoryPricesScreen -> Global Item Price & Material Price
        await tapSidebar('قائمة أسعار الموديلات');
        await tapButton('إضافة سعر موديل');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'هودي');
        await tester.enterText(formFields.at(1), '30');
        await tapButton('حفظ');
        expect(find.text('هودي'), findsWidgets);
        await clearSnackBarsAndSettle();

        // Material price chip
        await tester.tap(find.textContaining('خيط ألوان').first);
        await tester.pumpAndSettle();
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '45');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // Visit read/report factory routes
        await tapSidebar('إجمالي كميات الأصناف');
        await tapSidebar('إجمالي المرتجعات للكل');

        // 5. ExpensesTreasuryScreen -> Expense + Income + Cash Wallet
        await tapSidebar('المصروفات اليومية والخزينة');
        await tapButton('إضافة مصروف');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'فاتورة كهرباء');
        await tester.enterText(formFields.at(1), '300');
        await tapButton('حفظ');
        expect(find.text('فاتورة كهرباء'), findsWidgets);
        await clearSnackBarsAndSettle();

        await tapButton('إضافة إيراد');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '1200');
        await tester.enterText(formFields.at(1), 'إيراد مبيعات');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        await tapSidebar('مصاريف الكاش (ملاحظات)');

        // 6. SuppliersScreen -> Add Supplier -> Open Ledger -> Add Advance
        await tapSidebar('سلف الموردين');
        await tapButton('إضافة مورد جديد');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'مورد النسيج');
        await tapButton('حفظ');
        expect(find.text('حفظ'), findsNothing);
        expect(find.text('مورد النسيج'), findsWidgets);
        await clearSnackBarsAndSettle();

        await tapButton('كشف الحساب');
        await tapButton('سلفة / حركة جديدة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '800');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // 7. DebtsScreen -> Open Movements -> Add Debt Movement
        await tapSidebar('الديون والمستحقات');
        await tapButton('الحركات');
        await tapButton('إضافة حركة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '250');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // 8. EmployeesScreen -> Add -> Save
        await tapSidebar('العمال والموظفين');
        await tapButton('إضافة عامل');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'أحمد محمد');
        await tester.enterText(formFields.at(3), '200');
        await tapButton('حفظ');
        expect(find.text('إضافة عامل جديد'), findsNothing);
        expect(find.text('أحمد محمد'), findsWidgets);
        await clearSnackBarsAndSettle();

        // 9. AttendanceScreen -> AttendanceForm -> Save & AttendanceRulesScreen -> Save
        await tapSidebar('تسجيل الحضور والانصراف');
        await tapButton('تسجيل حضور');
        await tapButton('حفظ وحساب الساعات');
        await clearSnackBarsAndSettle();

        await tapSidebar('قواعد حضور الإنتاج والعمال');
        final ruleFields = find.byType(TextField);
        await tester.enterText(ruleFields.at(0), '08:00:00');
        await tapButton('حفظ القواعد');
        await clearSnackBarsAndSettle();

        // 10. EmployeeAdvancesScreen -> Add -> Save
        await tapSidebar('سلف العمال');
        await tapButton('إضافة سلفة / سداد');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '150');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        // 11. SalariesScreen & Reports
        await tapSidebar('كشوفات الرواتب');
        await tapSidebar('تقارير دفع العمال');
        await tapSidebar('الملخص الشامل');

        // 12. RegularSalesScreen -> Add Invoice -> Save
        await tapSidebar('فواتير المبيعات العادية');
        await tapButton('إنشاء فاتورة جديدة');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        formFields = find.byType(TextFormField);
        // 0: clientName, 1: phone, 2: item name, 3: sacks, 4: doz, 5: pieces, 6: unitPrice
        await tester.enterText(formFields.at(0), 'عميل نقدي');
        await tester.enterText(formFields.at(2), 'تيشيرت قطن');
        await tester.enterText(formFields.at(5), '10');
        await tester.enterText(formFields.at(6), '100');
        await tapButton('حفظ الفاتورة');
        expect(find.text('عميل نقدي'), findsWidgets);
        await clearSnackBarsAndSettle();

        // 13. PrivateSalesScreen -> Special Client -> Price -> Invoice -> Account Ledger
        await tapSidebar('المبيعات الخاصة والحسابات');
        await tapButton('إضافة عميل حساب خاص');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'عميل خاص VIP');
        await tapButton('حفظ');
        expect(find.text('عميل خاص VIP'), findsWidgets);
        await clearSnackBarsAndSettle();

        await tapButton('أسعار العملاء الخاصة');
        await tapButton('إضافة تسعيرة');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'بنطلون جينز');
        await tester.enterText(formFields.at(2), '120');
        await tapButton('حفظ');
        await clearSnackBarsAndSettle();

        await tapButton('الفواتير الخاصة');
        await tapButton('فاتورة مبيعات خاصة جديدة');
        formFields = find.byType(TextFormField);
        // Each invoice line has name, code, sacks, dozen, pieces, and price fields.
        await tester.enterText(formFields.at(0), 'بنطلون جينز');
        await tester.enterText(formFields.at(4), '5');
        await tester.tap(find.byTooltip('جلب السعر من كتالوج العميل').first);
        await tester.pumpAndSettle();
        await tapButton('إضافة صنف آخر للفاتورة');
        await tester.pumpAndSettle();
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(6), 'بنطلون جينز');
        await tester.enterText(formFields.at(10), '2');
        await tester.tap(find.byTooltip('جلب السعر من كتالوج العميل').last);
        await tester.pumpAndSettle();
        await tapButton('حفظ وإصدار الفاتورة وترحيلها للحساب');
        await clearSnackBarsAndSettle();

        await tapButton('العملاء وكشف الحساب');
        await tapButton('فواتير العميل');
        await tester.pumpAndSettle();
        final editInvoiceButton = find.byTooltip('تعديل الفاتورة').last;
        await tester.ensureVisible(editInvoiceButton);
        await tester.tap(editInvoiceButton);
        await tester.pumpAndSettle();
        expect(find.text('تعديل فاتورة خاصة #1'), findsOneWidget);
        await tapButton('حفظ تعديلات الفاتورة');
        await clearSnackBarsAndSettle();
        await tapButton('كشف الحساب');
        await tester.pumpAndSettle();
        await tapButton('تسجيل سداد نقدي');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '200');
        await tapButton('حفظ الدفعة وقيدها بالحساب');
        await clearSnackBarsAndSettle();

        await tapButton('تسجيل رصيد سابق / تسوية');
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '50');
        await tapButton('حفظ الرصيد وترحيله للحساب');
        await clearSnackBarsAndSettle();

        final editEntryButton = find.byTooltip('تعديل').last;
        await tester.ensureVisible(editEntryButton);
        await tester.tap(editEntryButton);
        await tester.pumpAndSettle();
        expect(find.text('تعديل حركة مالية: عميل خاص VIP'), findsOneWidget);
        formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), '75');
        await tapButton('حفظ التعديلات');
        await clearSnackBarsAndSettle();

        // 14. SyncCenterScreen -> Verify screen renders cleanly
        await tapSidebar('المزامنة و Google Drive');
        expect(find.text('المزامنة الاحتياطية مع Google Drive'), findsOneWidget);

        // 15. SettingsScreen -> Save General Settings
        await tapSidebar('إعدادات النظام والثيمات');
        await tapButton('حفظ كافة الإعدادات');
        await clearSnackBarsAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  testWidgets('Mobile (390x844 Android): Drawer, BottomBar, Add & Save forms without overflow', (
    WidgetTester tester,
  ) async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith(_TestMemoryDbController.new),
        ],
        child: const TersFactoryApp(),
      ),
    );
    await tester.pumpAndSettle();

    final loginFields = find.byType(TextFormField);
    await tester.enterText(loginFields.at(0), '1');
    await tester.enterText(loginFields.at(1), '1');
    await tester.tap(find.text('تسجيل الدخول').last);
    await tester.pumpAndSettle();

    // Bottom NavigationBar -> Factories -> Add -> Save
    await tester.tap(find.text('المصانع').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة مصنع').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'مصنع الموبايل');
    await tester.tap(find.text('حفظ').last);
    await tester.pumpAndSettle();
    expect(find.text('مصنع الموبايل'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  test(
    'NativeDatabase.createInBackground with WAL + FK writes cleanly on real temp file',
    () async {
      final dir = await Directory.systemTemp.createTemp('ters_db_save_test_');
      final file = File('${dir.path}/test.sqlite');
      final db = AppDatabase(
        NativeDatabase.createInBackground(
          file,
          setup: (db) {
            db.execute('PRAGMA foreign_keys = ON;');
            db.execute('PRAGMA journal_mode = WAL;');
            db.execute('PRAGMA synchronous = NORMAL;');
          },
        ),
      );
      try {
        await db.ensureDefaultSeedData();
        await db
            .into(db.factories)
            .insert(
              FactoriesCompanion.insert(name: 'مصنع اختبار فعلي'),
            );
        final rows = await db.select(db.factories).get();
        expect(rows.length, 1);
        expect(rows.first.name, 'مصنع اختبار فعلي');
      } finally {
        await db.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
