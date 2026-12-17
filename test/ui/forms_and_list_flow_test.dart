import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/data/repositories/repositories.dart';
import 'package:clothing_factory/l10n/app_localizations.dart';
import 'package:clothing_factory/ui/features/factories/factory_detail_forms.dart';
import 'package:clothing_factory/ui/features/factories/factory_forms.dart';
import 'package:clothing_factory/ui/features/inventory/materials_products_screen.dart';

class _TestDatabaseController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

Widget _buildTestHarness({
  required SharedPreferences prefs,
  required Widget home,
  void Function(WidgetRef ref)? onRef,
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      databaseProvider.overrideWith(_TestDatabaseController.new),
    ],
    child: Consumer(
      builder: (context, ref, _) {
        onRef?.call(ref);
        final themeState = ref.watch(themeControllerProvider);
        return MaterialApp(
          theme: themeState.lightTheme,
          darkTheme: themeState.darkTheme,
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        );
      },
    ),
  );
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  testWidgets('FactoryFormPage Add: empty defaults, validation, unsaved guard, and Save', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      _buildTestHarness(
        prefs: prefs,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<bool>(
                      builder: (_) => const FactoryFormPage(),
                    ),
                  );
                },
                child: const Text('فتح نموذج المصنع'),
              ),
            ),
          ),
        ),
        onRef: (ref) => capturedRef = ref,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('فتح نموذج المصنع'));
    await tester.pumpAndSettle();

    // Form opens empty with faded hint (no hardcoded '0')
    expect(find.text('إضافة مصنع جديد'), findsOneWidget);
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    expect(tester.widget<TextFormField>(fields.at(0)).controller?.text, isEmpty);
    expect(tester.widget<TextFormField>(fields.at(1)).controller?.text, isEmpty);

    // Submitting empty shows required validation error
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('يرجى إدخال اسم المصنع'), findsOneWidget);

    // Typing unsaved data activates unsaved-changes confirmation guard on back
    await tester.enterText(fields.at(0), 'مصنع النور الجديد');
    await tester.pump();
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);

    // Keep editing dismisses confirmation and stays on form
    await tester.tap(find.text('متابعة التعديل'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة مصنع جديد'), findsOneWidget);

    // Enter phone & Save -> pops back and persists factory to Drift DB
    await tester.enterText(fields.at(1), '01001234567');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('فتح نموذج المصنع'), findsOneWidget);
    final savedFactories = await tester.runAsync(
      () => capturedRef.read(manufacturingRepositoryProvider).watchFactories().first,
    );
    expect(savedFactories, isNotNull);
    expect(savedFactories!.length, 1);
    expect(savedFactories.first.name, 'مصنع النور الجديد');
    expect(savedFactories.first.phone, '01001234567');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('FactoryFormPage Edit: pre-fills existing record and updates DB', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late WidgetRef capturedRef;
    FactoryRecord? seededFactory;

    await tester.pumpWidget(
      _buildTestHarness(
        prefs: prefs,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<bool>(
                      builder: (_) => FactoryFormPage(existing: seededFactory),
                    ),
                  );
                },
                child: const Text('تعديل المصنع'),
              ),
            ),
          ),
        ),
        onRef: (ref) => capturedRef = ref,
      ),
    );
    await tester.pumpAndSettle();

    final repo = capturedRef.read(manufacturingRepositoryProvider);
    await tester.runAsync(() async {
      await repo.saveFactory(name: 'مصنع قديم', phone: '01112223334');
      seededFactory = (await repo.watchFactories().first).first;
    });

    await tester.tap(find.text('تعديل المصنع'));
    await tester.pumpAndSettle();

    expect(find.text('تعديل بيانات المصنع'), findsOneWidget);
    final fields = find.byType(TextFormField);
    expect(tester.widget<TextFormField>(fields.at(0)).controller?.text, 'مصنع قديم');
    expect(tester.widget<TextFormField>(fields.at(1)).controller?.text, '01112223334');

    await tester.enterText(fields.at(0), 'مصنع محدث');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final updated = await tester.runAsync(() => repo.watchFactories().first);
    expect(updated, isNotNull);
    expect(updated!.length, 1);
    expect(updated.first.name, 'مصنع محدث');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('MaterialsScreen handles empty state, deletion confirmation, and Undo SnackBar', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      _buildTestHarness(
        prefs: prefs,
        home: const Scaffold(body: MaterialsScreen()),
        onRef: (ref) => capturedRef = ref,
      ),
    );
    await tester.pumpAndSettle();

    // Initially displays empty state
    expect(find.text('لا توجد خامات مطابقة للبحث'), findsOneWidget);

    // Insert a material and verify content state renders
    final repo = capturedRef.read(inventorySalesRepositoryProvider);
    await tester.runAsync(
      () => repo.saveRawMaterial(name: 'قماش قطن', quantity: 25, unit: 'كيلو'),
    );
    await tester.pumpAndSettle();

    expect(find.text('قماش قطن'), findsWidgets);

    // Open popup menu -> tap Delete -> confirm dialog -> verify deleted + Undo SnackBar
    await tester.tap(find.byTooltip('خيارات').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف').last);
    await tester.pumpAndSettle();

    expect(find.text('حذف خامة'), findsOneWidget);
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    expect(find.text('قماش قطن'), findsNothing);
    expect(find.text('تراجع'), findsOneWidget);

    // Tapping Undo restores the deleted raw material
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();

    final restored = await tester.runAsync(() => repo.watchRawMaterials().first);
    expect(restored, isNotNull);
    expect(restored!.length, 1);
    expect(restored.first.name, 'قماش قطن');
    expect(find.text('قماش قطن'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets(
    'Factory output add hides removed material fields while edit preserves legacy fields',
    (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      late WidgetRef capturedRef;
      late int capturedFactoryId;

      await tester.pumpWidget(
        _buildTestHarness(
          prefs: prefs,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => FactoryOutputFormPage(factoryId: capturedFactoryId),
                    ),
                  ),
                  child: const Text('إضافة خروج'),
                ),
              ),
            ),
          ),
          onRef: (ref) => capturedRef = ref,
        ),
      );
      await tester.pumpAndSettle();

      final repository = capturedRef.read(manufacturingRepositoryProvider);
      final factoryId = await tester.runAsync(() => repository.saveFactory(name: 'مصنع الاختبار'));
      expect(factoryId, isNotNull);
      capturedFactoryId = factoryId!;

      await tester.tap(find.text('إضافة خروج'));
      await tester.pumpAndSettle();
      expect(find.text('نوع الخامة'), findsNothing);
      expect(find.text('كمية الخامة'), findsNothing);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      final outputId = await tester.runAsync(
        () => repository.saveFactoryOutput(
          factoryId: capturedFactoryId,
          itemName: 'موديل قديم',
          quantity: 12,
          dateStr: '2026-12-17',
          materialType: 'قطن',
          materialQuantity: 4.5,
        ),
      );
      final output = (await tester.runAsync(
        () => repository.getFactoryLedger(capturedFactoryId),
      ))!.outputs.single;
      expect(outputId, output.id);

      await tester.pumpWidget(
        _buildTestHarness(
          prefs: prefs,
          home: FactoryOutputFormPage(factoryId: capturedFactoryId, existing: output),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('نوع الخامة'), findsOneWidget);
      expect(find.text('كمية الخامة'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );
}
