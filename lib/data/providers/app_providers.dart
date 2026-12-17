import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../ui/core/theme/theme_presets.dart';
import '../database/app_database.dart';

/// App-wide SharedPreferences instance initialized in `main()`.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

/// Holds the active [AppDatabase] and supports safe hot-reopen after backup restore.
class DatabaseController extends Notifier<AppDatabase> {
  @override
  AppDatabase build() {
    final db = AppDatabase();
    ref.onDispose(() {
      db.close();
    });
    return db;
  }

  /// Closes the current database connection, lets [replaceFileAction] swap the SQLite file,
  /// and opens a fresh [AppDatabase] instance causing all watching providers to reload.
  Future<void> replaceDatabaseFile(Future<void> Function() replaceFileAction) async {
    final oldDb = state;
    await oldDb.checkpointWal();
    await oldDb.close();
    await replaceFileAction();
    final newDb = AppDatabase();
    await newDb.ensureDefaultSeedData();
    state = newDb;
  }
}

final databaseProvider = NotifierProvider<DatabaseController, AppDatabase>(
  DatabaseController.new,
);

/// Reactive stream of row #1 in `settings`.
final settingsStreamProvider = StreamProvider<SettingRecord?>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.settings)..where((t) => t.id.equals(1))).watchSingleOrNull();
});

/// Parsed set of enabled module keys from `settings.modulesEnabled`.
final enabledModulesProvider = Provider<Set<String>>((ref) {
  final setting = ref.watch(settingsStreamProvider).valueOrNull;
  final raw = setting?.modulesEnabled;
  if (raw == null || raw.trim().isEmpty) {
    return kAllModuleKeys.toSet();
  }
  return raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
});

/// Authenticated session user state.
class AuthState {
  const AuthState({
    this.isLoggedIn = false,
    this.userId,
    this.username,
  });

  final bool isLoggedIn;
  final int? userId;
  final String? username;

  AuthState copyWith({bool? isLoggedIn, int? userId, String? username}) {
    return AuthState(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  static const String _prefUserId = 'auth_user_id';
  static const String _prefUsername = 'auth_username';

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final uid = prefs.getInt(_prefUserId);
    final uname = prefs.getString(_prefUsername);
    if (uid != null && uname != null && uname.isNotEmpty) {
      return AuthState(isLoggedIn: true, userId: uid, username: uname);
    }
    return const AuthState(isLoggedIn: false);
  }

  /// Validates credentials against `users` table (trimmed username & exact password match).
  Future<bool> login(String username, String password) async {
    final db = ref.read(databaseProvider);
    final trimmed = username.trim();
    final user = await (db.select(
      db.users,
    )..where((t) => t.username.equals(trimmed))).getSingleOrNull();
    if (user == null || user.password != password) {
      return false;
    }
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_prefUserId, user.id);
    await prefs.setString(_prefUsername, user.username);
    state = AuthState(isLoggedIn: true, userId: user.id, username: user.username);
    return true;
  }

  Future<void> logout() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_prefUserId);
    await prefs.remove(_prefUsername);
    state = const AuthState(isLoggedIn: false);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Persistent UI theme state covering 10 presets, Light/Dark/System mode, and 25 custom tokens.
class ThemeState {
  const ThemeState({
    required this.presetId,
    required this.themeMode,
    required this.customTokens,
  });

  final String presetId;
  final ThemeMode themeMode;
  final CustomThemeTokens customTokens;

  bool get isDark => themeMode == ThemeMode.dark;

  CustomThemeTokens get activeTokens {
    if (presetId == 'custom') return customTokens;
    return AppThemeBuilder.findPresetByIdOrHex(presetId: presetId).tokens;
  }

  ThemeData get lightTheme => AppThemeBuilder.build(tokens: activeTokens, isDark: false);
  ThemeData get darkTheme => AppThemeBuilder.build(tokens: activeTokens, isDark: true);

  ThemeState copyWith({
    String? presetId,
    ThemeMode? themeMode,
    CustomThemeTokens? customTokens,
  }) {
    return ThemeState(
      presetId: presetId ?? this.presetId,
      themeMode: themeMode ?? this.themeMode,
      customTokens: customTokens ?? this.customTokens,
    );
  }
}

class ThemeController extends Notifier<ThemeState> {
  static const String _prefPreset = 'theme_preset_id';
  static const String _prefDark = 'theme_is_dark';
  static const String _prefThemeMode = 'theme_mode';
  static const String _prefCustomJson = 'theme_custom_tokens';

  @override
  ThemeState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final setting = ref.watch(settingsStreamProvider).valueOrNull;

    final savedPreset = prefs.getString(_prefPreset);
    final savedMode = prefs.getString(_prefThemeMode);
    final legacyIsDark = prefs.getBool(_prefDark);
    final ThemeMode themeMode;
    if (savedMode == 'dark') {
      themeMode = ThemeMode.dark;
    } else if (savedMode == 'light') {
      themeMode = ThemeMode.light;
    } else if (savedMode == 'system') {
      themeMode = ThemeMode.system;
    } else if (legacyIsDark != null) {
      themeMode = legacyIsDark ? ThemeMode.dark : ThemeMode.light;
    } else {
      themeMode = ThemeMode.system;
    }

    final rawCustom = prefs.getString(_prefCustomJson);

    CustomThemeTokens customTokens = const CustomThemeTokens();
    if (rawCustom != null && rawCustom.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCustom);
        if (decoded is Map<String, dynamic>) {
          customTokens = CustomThemeTokens.fromHexMap(decoded);
        }
      } catch (_) {}
    } else if (setting != null) {
      customTokens = CustomThemeTokens.fromHexMap({
        'primary': setting.themeColor,
        'danger': setting.dangerColor,
        'edit': setting.editColor,
        'save': setting.saveColor,
        'add': setting.addColor,
        'background': setting.backgroundColor,
      });
    }

    final presetId =
        savedPreset ?? AppThemeBuilder.findPresetByIdOrHex(themeHex: setting?.themeColor).id;

    return ThemeState(
      presetId: presetId,
      themeMode: themeMode,
      customTokens: customTokens,
    );
  }

  Future<void> selectPreset(String presetId) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefPreset, presetId);
    final preset = AppThemeBuilder.findPresetByIdOrHex(presetId: presetId);

    final db = ref.read(databaseProvider);
    await (db.update(db.settings)..where((t) => t.id.equals(1))).write(
      SettingsCompanion(
        themeColor: Value(preset.primaryHex),
        dangerColor: Value(colorToHex(preset.tokens.danger)),
        editColor: Value(colorToHex(preset.tokens.edit)),
        saveColor: Value(colorToHex(preset.tokens.save)),
        addColor: Value(colorToHex(preset.tokens.add)),
        backgroundColor: Value(colorToHex(preset.tokens.background)),
      ),
    );
    state = state.copyWith(presetId: presetId);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefThemeMode, mode.name);
    await prefs.setBool(_prefDark, mode == ThemeMode.dark);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> toggleDarkMode([bool? forceDark]) async {
    final nextDark = forceDark ?? !state.isDark;
    await setThemeMode(nextDark ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> updateCustomToken(String key, Color color) async {
    final nextTokens = state.customTokens.copyWithToken(key, color);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefPreset, 'custom');
    await prefs.setString(_prefCustomJson, jsonEncode(nextTokens.toHexMap()));

    final db = ref.read(databaseProvider);
    await (db.update(db.settings)..where((t) => t.id.equals(1))).write(
      SettingsCompanion(
        themeColor: Value(colorToHex(nextTokens.primary)),
        dangerColor: Value(colorToHex(nextTokens.danger)),
        editColor: Value(colorToHex(nextTokens.edit)),
        saveColor: Value(colorToHex(nextTokens.save)),
        addColor: Value(colorToHex(nextTokens.add)),
        backgroundColor: Value(colorToHex(nextTokens.background)),
      ),
    );

    state = state.copyWith(presetId: 'custom', customTokens: nextTokens);
  }

  Future<void> resetCustomTokens() async {
    const def = CustomThemeTokens();
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_prefCustomJson);
    state = state.copyWith(presetId: 'default', customTokens: def);
    await selectPreset('default');
  }
}

final themeControllerProvider = NotifierProvider<ThemeController, ThemeState>(
  ThemeController.new,
);

/// Controls active UI locale (`ar` primary RTL / `en` optional LTR).
class LocaleController extends Notifier<Locale> {
  static const String _prefLocale = 'app_locale_code';

  @override
  Locale build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final code = prefs.getString(_prefLocale) ?? 'ar';
    return Locale(code);
  }

  Future<void> setLocale(String languageCode) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefLocale, languageCode);
    state = Locale(languageCode);
  }
}

final localeControllerProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);
