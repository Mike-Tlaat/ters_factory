import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../database/app_database.dart';
import '../providers/app_providers.dart';

/// Metadata manifest embedded inside every `.zip` / `.tersbak` backup archive.
class BackupManifest {
  const BackupManifest({
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAtUtc,
    required this.platform,
    required this.factoryName,
    required this.dbChecksumSha256,
    required this.dbBytesLength,
    required this.imageCount,
    required this.tableCounts,
  });

  final String appVersion;
  final int schemaVersion;
  final DateTime createdAtUtc;
  final String platform;
  final String factoryName;
  final String dbChecksumSha256;
  final int dbBytesLength;
  final int imageCount;
  final Map<String, int> tableCounts;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'appVersion': appVersion,
    'schemaVersion': schemaVersion,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'platform': platform,
    'factoryName': factoryName,
    'dbChecksumSha256': dbChecksumSha256,
    'dbBytesLength': dbBytesLength,
    'imageCount': imageCount,
    'tableCounts': tableCounts,
  };

  static BackupManifest? tryFromJson(Map<String, dynamic> json) {
    final checksum = json['dbChecksumSha256']?.toString();
    final created = DateTime.tryParse(json['createdAtUtc']?.toString() ?? '');
    if (checksum == null || created == null) return null;
    final rawCounts = json['tableCounts'];
    final counts = <String, int>{};
    if (rawCounts is Map) {
      for (final e in rawCounts.entries) {
        counts[e.key.toString()] = int.tryParse(e.value.toString()) ?? 0;
      }
    }
    return BackupManifest(
      appVersion: json['appVersion']?.toString() ?? '1.0.0',
      schemaVersion: int.tryParse(json['schemaVersion']?.toString() ?? '1') ?? 1,
      createdAtUtc: created.toUtc(),
      platform: json['platform']?.toString() ?? 'unknown',
      factoryName: json['factoryName']?.toString() ?? 'مصنع الملابس',
      dbChecksumSha256: checksum,
      dbBytesLength: int.tryParse(json['dbBytesLength']?.toString() ?? '0') ?? 0,
      imageCount: int.tryParse(json['imageCount']?.toString() ?? '0') ?? 0,
      tableCounts: counts,
    );
  }
}

/// Complete ZIP archive payload + parsed manifest ready for export or upload.
class BuiltBackupBundle {
  const BuiltBackupBundle({
    required this.zipBytes,
    required this.manifest,
    required this.suggestedFileName,
  });

  final Uint8List zipBytes;
  final BackupManifest manifest;
  final String suggestedFileName;
}

/// Manages local ZIP snapshot creation, integrity inspection, and atomic database+images restore.
class BackupRestoreService {
  const BackupRestoreService._();

  static const String manifestEntryName = 'manifest.json';
  static const String dbEntryName = 'ters_factory.sqlite';

  /// Collects counts of key ERP tables for backup comparison previews.
  static Future<Map<String, int>> collectTableCounts(AppDatabase db) async {
    const tables = <String>[
      'employees',
      'attendance',
      'factories',
      'factory_outputs',
      'factory_returns',
      'suppliers',
      'daily_expenses',
      'daily_income',
      'products',
      'client_invoices',
      'special_invoices',
    ];
    final map = <String, int>{};
    for (final t in tables) {
      final row = await db.customSelect('SELECT COUNT(*) AS c FROM "$t";').getSingle();
      map[t] = row.read<int>('c');
    }
    return map;
  }

  /// Computes a quick live snapshot of current local DB state (checksum + counts) without zipping images.
  static Future<BackupManifest> readCurrentLocalState(AppDatabase db) async {
    await db.checkpointWal();
    final dbFile = await LocalStoragePaths.databaseFile();
    final dbBytes = await dbFile.exists() ? await dbFile.readAsBytes() : Uint8List(0);
    final sha = sha256.convert(dbBytes).toString();
    final uploadsDir = await LocalStoragePaths.uploadsRootDir();
    int imgCount = 0;
    if (await uploadsDir.exists()) {
      await for (final entity in uploadsDir.list(recursive: true, followLinks: false)) {
        if (entity is File) imgCount++;
      }
    }
    final setting = await (db.select(db.settings)..where((t) => t.id.equals(1))).getSingleOrNull();
    final counts = await collectTableCounts(db);

    return BackupManifest(
      appVersion: '1.0.0',
      schemaVersion: db.schemaVersion,
      createdAtUtc: DateTime.now().toUtc(),
      platform: defaultTargetPlatform.name,
      factoryName: setting?.factoryName ?? 'مصنع الملابس',
      dbChecksumSha256: sha,
      dbBytesLength: dbBytes.length,
      imageCount: imgCount,
      tableCounts: counts,
    );
  }

  /// Creates a portable compressed ZIP containing `ters_factory.sqlite`, `uploads/*`, and `manifest.json`.
  static Future<BuiltBackupBundle> createBackupBundle(AppDatabase db) async {
    await db.checkpointWal();
    final dbFile = await LocalStoragePaths.databaseFile();
    if (!await dbFile.exists()) {
      throw StateError('لم يتم العثور على ملف قاعدة البيانات المحلية');
    }

    final dbBytes = await dbFile.readAsBytes();
    final sha = sha256.convert(dbBytes).toString();
    final uploadsDir = await LocalStoragePaths.uploadsRootDir();
    final counts = await collectTableCounts(db);
    final setting = await (db.select(db.settings)..where((t) => t.id.equals(1))).getSingleOrNull();

    final archive = Archive();
    archive.addFile(ArchiveFile(dbEntryName, dbBytes.length, dbBytes));

    int imgCount = 0;
    if (await uploadsDir.exists()) {
      await for (final entity in uploadsDir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          final rel = p.relative(entity.path, from: uploadsDir.path).replaceAll('\\', '/');
          final bytes = await entity.readAsBytes();
          archive.addFile(ArchiveFile('uploads/$rel', bytes.length, bytes));
          imgCount++;
        }
      }
    }

    final nowUtc = DateTime.now().toUtc();
    final manifest = BackupManifest(
      appVersion: '1.0.0',
      schemaVersion: db.schemaVersion,
      createdAtUtc: nowUtc,
      platform: defaultTargetPlatform.name,
      factoryName: setting?.factoryName ?? 'مصنع الملابس',
      dbChecksumSha256: sha,
      dbBytesLength: dbBytes.length,
      imageCount: imgCount,
      tableCounts: counts,
    );

    final manifestBytes = utf8.encode(jsonEncode(manifest.toJson()));
    archive.addFile(ArchiveFile(manifestEntryName, manifestBytes.length, manifestBytes));

    final zipData = ZipEncoder().encode(archive);
    if (zipData == null) {
      throw StateError('فشل ضغط أرشيف النسخة الاحتياطية');
    }

    final stamp = nowUtc
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-')
        .substring(0, 19);
    final fileName = 'ters_factory_backup_$stamp.zip';

    return BuiltBackupBundle(
      zipBytes: Uint8List.fromList(zipData),
      manifest: manifest,
      suggestedFileName: fileName,
    );
  }

  /// Validates a backup ZIP and returns its embedded [BackupManifest] (if present).
  static BackupManifest? inspectBackupZip(Uint8List zipBytes) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final dbEntry = archive.findFile(dbEntryName);
    if (dbEntry == null) {
      throw const FormatException('الأرشيف لا يحتوي على قاعدة بيانات $dbEntryName');
    }
    final manifestEntry = archive.findFile(manifestEntryName);
    if (manifestEntry == null) return null;

    final jsonMap = jsonDecode(utf8.decode(manifestEntry.content as List<int>));
    if (jsonMap is! Map<String, dynamic>) return null;
    final manifest = BackupManifest.tryFromJson(jsonMap);
    if (manifest != null) {
      final actualSha = sha256.convert(dbEntry.content as List<int>).toString();
      if (actualSha != manifest.dbChecksumSha256) {
        throw const FormatException('تحقق سلامة الملف فشل: تغيّرت بصمة قاعدة البيانات');
      }
    }
    return manifest;
  }

  /// Atomically restores SQLite database + `uploads/*` images from [zipBytes],
  /// saving a pre-restore safety snapshot first and hot-reopening [databaseProvider].
  static Future<BackupManifest?> restoreFromBackupZip(
    WidgetRef ref,
    Uint8List zipBytes, {
    String providerLabel = 'local_zip',
    String? fileName,
  }) async {
    final manifest = inspectBackupZip(zipBytes);
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final dbEntry = archive.findFile(dbEntryName)!;
    final restoredDbBytes = dbEntry.content as List<int>;

    // Save pre-restore safety backup before swapping live database.
    final currentDb = ref.read(databaseProvider);
    try {
      final safety = await createBackupBundle(currentDb);
      final root = await LocalStoragePaths.dataRootDir();
      final safetyDir = Directory(p.join(root.path, 'safety_backups'));
      if (!await safetyDir.exists()) await safetyDir.create(recursive: true);
      final safetyFile = File(p.join(safetyDir.path, 'pre_restore_${safety.suggestedFileName}'));
      await safetyFile.writeAsBytes(safety.zipBytes, flush: true);
    } catch (_) {
      // Proceed even if safety snapshot fails (e.g., brand new DB).
    }

    await ref.read(databaseProvider.notifier).replaceDatabaseFile(() async {
      final dbFile = await LocalStoragePaths.databaseFile();
      final walFile = File('${dbFile.path}-wal');
      final shmFile = File('${dbFile.path}-shm');
      if (await walFile.exists()) await walFile.delete();
      if (await shmFile.exists()) await shmFile.delete();
      await dbFile.writeAsBytes(restoredDbBytes, flush: true);

      // Extract uploads folder cleanly.
      final uploadsRoot = await LocalStoragePaths.uploadsRootDir();
      for (final file in archive.files) {
        if (!file.isFile) continue;
        if (!file.name.startsWith('uploads/')) continue;
        final rel = file.name.substring('uploads/'.length);
        if (rel.contains('..') || rel.isEmpty) continue;
        final outFile = File(p.joinAll([uploadsRoot.path, ...rel.split('/')]));
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>, flush: true);
      }
    });

    final newDb = ref.read(databaseProvider);
    await newDb
        .into(newDb.syncLogs)
        .insert(
          SyncLogsCompanion.insert(
            action: 'restore',
            provider: providerLabel,
            fileName: Value(fileName),
            checksum: Value(manifest?.dbChecksumSha256),
            status: 'success',
            details: Value(
              manifest != null
                  ? 'استعادة ${manifest.imageCount} صورة، المصنع: ${manifest.factoryName}'
                  : 'استعادة ناجحة',
            ),
            createdAt: DateTime.now().toIso8601String(),
          ),
        );

    return manifest;
  }
}
