import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../database/app_database.dart';

/// Persists uploaded product, invoice, factory output, and logo images inside local app storage.
class ImageStorageService {
  const ImageStorageService._();

  /// Copies [sourceFile] into `uploads/<category>/<timestamp>_<name>` and returns a portable relative path.
  static Future<String> saveImageFile(File sourceFile, {required String category}) async {
    final uploadsRoot = await LocalStoragePaths.uploadsRootDir();
    final safeCategory = category.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final targetDir = Directory(p.join(uploadsRoot.path, safeCategory));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = p.extension(sourceFile.path).toLowerCase();
    final safeExt = ext.isEmpty ? '.jpg' : ext;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final destFileName = '${safeCategory}_$stamp$safeExt';
    final destFile = File(p.join(targetDir.path, destFileName));
    await sourceFile.copy(destFile.path);
    return 'uploads/$safeCategory/$destFileName';
  }

  /// Resolves a stored relative path (`uploads/...`) or absolute path into a readable local [File].
  static Future<File?> resolveImageFile(String? storedPath) async {
    if (storedPath == null || storedPath.trim().isEmpty) return null;
    final normalized = storedPath.trim().replaceAll('\\', '/');
    final direct = File(normalized);
    if (await direct.exists()) return direct;

    final dataRoot = await LocalStoragePaths.dataRootDir();
    final relative = normalized.startsWith('/') ? normalized.substring(1) : normalized;
    final inDataRoot = File(p.joinAll([dataRoot.path, ...relative.split('/')]));
    if (await inDataRoot.exists()) return inDataRoot;

    // Also try uploadsRoot directly if path omitted leading "uploads/"
    if (!relative.startsWith('uploads/')) {
      final uploadsRoot = await LocalStoragePaths.uploadsRootDir();
      final inUploads = File(p.joinAll([uploadsRoot.path, ...relative.split('/')]));
      if (await inUploads.exists()) return inUploads;
    }
    return null;
  }

  /// Decodes invoice `images` columns (JSON array or comma-separated fallback).
  static List<String> decodeImagePaths(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final trimmed = raw.trim();
    if (trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded.map((e) => e?.toString().trim() ?? '').where((e) => e.isNotEmpty).toList();
        }
      } catch (_) {}
    }
    return trimmed.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  /// Encodes multiple relative image paths into JSON string for database storage.
  static String? encodeImagePaths(List<String> paths) {
    final clean = paths.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (clean.isEmpty) return null;
    return jsonEncode(clean);
  }
}
