import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/main.dart';

class _LayoutMemDbController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

void main() {
  const sizes = <Size>[
    Size(360, 640),
    Size(412, 915),
    Size(600, 960),
    Size(800, 600),
    Size(1280, 720),
    Size(1920, 1080),
  ];

  testWidgets(
    'Dashboard & shell render without overflow across all target sizes and 1.5x text scale',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'auth_user_id': 1,
        'auth_username': '1',
      });
      final prefs = await SharedPreferences.getInstance();

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              databaseProvider.overrideWith(_LayoutMemDbController.new),
            ],
            child: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(1.5),
              ),
              child: const TersFactoryApp(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Failed at size $size');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
