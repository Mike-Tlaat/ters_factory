import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Manages system settings, module visibility toggles, authentication, and passwords.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<SettingRecord> getSettings() async {
    final row = await (_db.select(_db.settings)..where((t) => t.id.equals(1))).getSingleOrNull();
    if (row != null) return row;
    await _db.ensureDefaultSeedData();
    return (_db.select(_db.settings)..where((t) => t.id.equals(1))).getSingle();
  }

  /// Updates core factory info, attendance rules, and enabled module list.
  Future<void> updateSettings({
    required String factoryName,
    String? logo,
    String? productionRequiredCheckIn,
    String? regularRequiredCheckIn,
    required List<String> enabledModules,
  }) async {
    await (_db.update(_db.settings)..where((t) => t.id.equals(1))).write(
      SettingsCompanion(
        factoryName: Value(factoryName.trim().isEmpty ? 'مصنع الملابس' : factoryName.trim()),
        logo: Value(logo),
        productionRequiredCheckIn: Value(
          productionRequiredCheckIn == null || productionRequiredCheckIn.trim().isEmpty
              ? null
              : productionRequiredCheckIn.trim(),
        ),
        regularRequiredCheckIn: Value(
          regularRequiredCheckIn == null || regularRequiredCheckIn.trim().isEmpty
              ? null
              : regularRequiredCheckIn.trim(),
        ),
        modulesEnabled: Value(enabledModules.join(',')),
      ),
    );
  }

  /// Verifies the secondary invoice/protection password (`'12345'` default when unset).
  Future<bool> verifyInvoicePassword(String input) async {
    final setting = await getSettings();
    final stored = setting.invoicePasswordHash;
    if (stored == null || stored.trim().isEmpty) {
      return input == '12345';
    }
    if (stored.startsWith('sha256:')) {
      final hash = sha256.convert(utf8.encode(input)).toString();
      return stored == 'sha256:$hash';
    }
    return stored == input;
  }

  /// Sets a new secondary invoice/protection password stored hashed via SHA-256.
  Future<void> updateInvoicePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final valid = await verifyInvoicePassword(currentPassword);
    if (!valid) {
      throw StateError('كلمة مرور الفواتير الحالية غير صحيحة');
    }
    if (newPassword.trim().length < 3) {
      throw ArgumentError('كلمة المرور الجديدة يجب ألا تقل عن 3 أحرف');
    }
    final hash = sha256.convert(utf8.encode(newPassword)).toString();
    await (_db.update(_db.settings)..where((t) => t.id.equals(1))).write(
      SettingsCompanion(invoicePasswordHash: Value('sha256:$hash')),
    );
  }

  /// Changes login username/password after confirming current password (`settings_change_password`).
  Future<void> updateUserCredentials({
    required int userId,
    required String currentPassword,
    required String newUsername,
    String? newPassword,
  }) async {
    final user = await (_db.select(_db.users)..where((t) => t.id.equals(userId))).getSingleOrNull();
    if (user == null || user.password != currentPassword) {
      throw StateError('كلمة المرور الحالية غير صحيحة');
    }
    final cleanUsername = newUsername.trim();
    if (cleanUsername.isEmpty) {
      throw ArgumentError('اسم المستخدم لا يمكن أن يكون فارغاً');
    }
    await (_db.update(_db.users)..where((t) => t.id.equals(userId))).write(
      UsersCompanion(
        username: Value(cleanUsername),
        password: (newPassword != null && newPassword.isNotEmpty)
            ? Value(newPassword)
            : const Value.absent(),
      ),
    );
  }

  /// Resets login password using factory name verification (`forgot_password.php` flow).
  Future<void> resetPasswordWithFactoryVerification({
    required String username,
    required String factoryName,
    required String newPassword,
  }) async {
    final setting = await getSettings();
    if (setting.factoryName.trim() != factoryName.trim()) {
      throw StateError('اسم المصنع المدخل غير مطابق للمسجل في الإعدادات');
    }
    final user = await (_db.select(
      _db.users,
    )..where((t) => t.username.equals(username.trim()))).getSingleOrNull();
    if (user == null) {
      throw StateError('اسم المستخدم غير موجود');
    }
    await (_db.update(_db.users)..where((t) => t.id.equals(user.id))).write(
      UsersCompanion(password: Value(newPassword)),
    );
  }

  /// Returns recent backup/sync audit log entries.
  Stream<List<SyncLogRecord>> watchSyncLogs({int limit = 25}) {
    return (_db.select(_db.syncLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.id)])
          ..limit(limit))
        .watch();
  }

  Future<void> logSyncEvent({
    required String action,
    required String provider,
    required String status,
    String? fileName,
    String? checksum,
    String? details,
  }) async {
    await _db
        .into(_db.syncLogs)
        .insert(
          SyncLogsCompanion.insert(
            action: action,
            provider: provider,
            fileName: Value(fileName),
            checksum: Value(checksum),
            status: status,
            details: Value(details),
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
  }
}
