import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/main.dart';

class _TestDatabaseController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

void main() {
  testWidgets('App boots to LoginScreen and authenticates default 1/1 user into Dashboard', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith(_TestDatabaseController.new),
        ],
        child: const TersFactoryApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تسجيل الدخول'), findsWidgets);

    // Enter default credentials '1' / '1'
    final textFields = find.byType(TextFormField);
    expect(textFields, findsNWidgets(2));
    await tester.enterText(textFields.at(0), '1');
    await tester.enterText(textFields.at(1), '1');

    await tester.tap(find.text('تسجيل الدخول').last);
    await tester.pumpAndSettle();

    // Dashboard should load cleanly
    expect(find.text('لوحة التحكم'), findsWidgets);
    expect(find.text('رصيد الخزينة الفعلي'), findsOneWidget);

    // Dispose tree cleanly and pump Drift's zero-duration stream cleanup timer
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
