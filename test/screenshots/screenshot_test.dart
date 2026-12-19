import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/providers/app_providers.dart';
import 'package:clothing_factory/main.dart';
import 'package:clothing_factory/ui/core/theme/theme_presets.dart';
import 'package:clothing_factory/ui/mobile/mobile_home_page.dart';

class _TestDatabaseController extends DatabaseController {
  @override
  AppDatabase build() {
    final db = AppDatabase(NativeDatabase.memory());
    ref.onDispose(() => db.close());
    return db;
  }
}

/// Loads the bundled Cairo family plus the Material icon font so goldens render real
/// Arabic text and icons instead of Ahem blocks.
Future<void> _loadFonts() async {
  final loader = FontLoader('Cairo');
  for (final weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    loader.addFont(Future<ByteData>.value(
      ByteData.view(File('assets/fonts/Cairo-$weight.ttf').readAsBytesSync().buffer),
    ));
  }
  await loader.load();

  // Lucide, so the design's own icons render instead of boxes.
  final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons-0.257.0/assets/lucide.ttf');
  if (lucide.existsSync()) {
    final l = FontLoader('packages/lucide_icons/Lucide');
    l.addFont(Future<ByteData>.value(ByteData.view(lucide.readAsBytesSync().buffer)));
    await l.load();
  }

  final root = Platform.environment['FLUTTER_ROOT'];
  final iconPath = root == null
      ? null
      : '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (iconPath != null && File(iconPath).existsSync()) {
    final icons = FontLoader('MaterialIcons');
    icons.addFont(Future<ByteData>.value(
      ByteData.view(File(iconPath).readAsBytesSync().buffer),
    ));
    await icons.load();
  }
}

void main() {
  Future<void> boot(WidgetTester tester, Size size) async {
    await _loadFonts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith(_TestDatabaseController.new),
        ],
        child: const TersFactoryApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> login(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '1');
    await tester.enterText(fields.at(1), '1');
    await tester.tap(find.text('تسجيل الدخول').last);
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('mobile 390x844', (WidgetTester tester) async {
    await boot(tester, const Size(390, 844));
    await shoot(tester, 'mobile_login');
    await login(tester);
    await shoot(tester, 'mobile_dashboard');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('mobile figma home 390x844', (WidgetTester tester) async {
    await _loadFonts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWith(_TestDatabaseController.new),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          theme: AppThemeBuilder.build(tokens: const CustomThemeTokens(), isDark: false),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: MobileHomePage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'figma_mobile_home');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('desktop 1440x900', (WidgetTester tester) async {
    await boot(tester, const Size(1440, 900));
    await login(tester);
    await shoot(tester, 'desktop_dashboard');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
