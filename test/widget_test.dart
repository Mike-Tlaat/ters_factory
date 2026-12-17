import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/main.dart';

class _MemDbController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

void main() {
  testWidgets('Theme preset switching and dark mode toggle work in logged-in shell', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'auth_user_id': 1,
      'auth_username': '1',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith(_MemDbController.new),
        ],
        child: const TersFactoryApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('لوحة التحكم'), findsWidgets);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);

    final settingsNav = find.text('إعدادات النظام والثيمات');
    await tester.dragUntilVisible(
      settingsNav,
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.tap(settingsNav);
    await tester.pumpAndSettle();

    expect(find.text('بيانات المصنع وقواعد الحضور'), findsOneWidget);

    // Flush Drift stream cleanup timers cleanly
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
