import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as gapis;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_providers.dart';
import '../repositories/repositories.dart';
import 'backup_restore_service.dart';

/// Metadata for a single cloud backup ZIP stored inside Google Drive (`TERS Factory Backups`).
class RemoteBackupItem {
  const RemoteBackupItem({
    required this.fileId,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
    this.checksum,
    this.factoryName,
    this.imageCount,
  });

  final String fileId;
  final String name;
  final DateTime modifiedTime;
  final int sizeBytes;
  final String? checksum;
  final String? factoryName;
  final int? imageCount;
}

enum SyncOutcomeStatus {
  idle,
  needsConfiguration,
  uploaded,
  alreadySynced,
  conflictDetected,
  restored,
  error,
}

class SyncOperationResult {
  const SyncOperationResult({
    required this.status,
    required this.message,
    this.remoteBackup,
    this.localManifest,
  });

  final SyncOutcomeStatus status;
  final String message;
  final RemoteBackupItem? remoteBackup;
  final BackupManifest? localManifest;
}

class GoogleDriveSyncState {
  const GoogleDriveSyncState({
    this.isBusy = false,
    this.isConnected = false,
    this.connectedEmail,
    this.desktopClientId = '',
    this.desktopClientSecret = '',
    this.lastSyncedAt,
    this.lastSyncedChecksum,
    this.remoteBackups = const [],
    this.lastMessage,
  });

  final bool isBusy;
  final bool isConnected;
  final String? connectedEmail;
  final String desktopClientId;
  final String desktopClientSecret;
  final DateTime? lastSyncedAt;
  final String? lastSyncedChecksum;
  final List<RemoteBackupItem> remoteBackups;
  final String? lastMessage;

  GoogleDriveSyncState copyWith({
    bool? isBusy,
    bool? isConnected,
    String? connectedEmail,
    String? desktopClientId,
    String? desktopClientSecret,
    DateTime? lastSyncedAt,
    String? lastSyncedChecksum,
    List<RemoteBackupItem>? remoteBackups,
    String? lastMessage,
  }) {
    return GoogleDriveSyncState(
      isBusy: isBusy ?? this.isBusy,
      isConnected: isConnected ?? this.isConnected,
      connectedEmail: connectedEmail ?? this.connectedEmail,
      desktopClientId: desktopClientId ?? this.desktopClientId,
      desktopClientSecret: desktopClientSecret ?? this.desktopClientSecret,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastSyncedChecksum: lastSyncedChecksum ?? this.lastSyncedChecksum,
      remoteBackups: remoteBackups ?? this.remoteBackups,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}

/// Platform-aware Google Drive OAuth & Backup Sync Coordinator for Windows Desktop & Android.
class GoogleDriveSyncController extends Notifier<GoogleDriveSyncState> {
  static const List<String> _scopes = <String>[drive.DriveApi.driveFileScope];
  static const String _backupFolderName = 'TERS Factory Backups';

  static const String _secClientId = 'gdrive_oauth_client_id';
  static const String _secClientSecret = 'gdrive_oauth_client_secret';
  static const String _secCredentialsJson = 'gdrive_oauth_credentials_v1';
  static const String _prefLastSyncAt = 'gdrive_last_sync_at';
  static const String _prefLastChecksum = 'gdrive_last_checksum';
  static const String _prefConnectedEmail = 'gdrive_connected_email';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  bool _mobileSignInInitialized = false;

  bool get _isDesktop => !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  GoogleDriveSyncState build() {
    Future.microtask(_loadInitialState);
    return const GoogleDriveSyncState();
  }

  Future<void> _loadInitialState() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final cid = await _secure.read(key: _secClientId) ?? '';
      final csec = await _secure.read(key: _secClientSecret) ?? '';
      final credsJson = await _secure.read(key: _secCredentialsJson);
      final lastSyncStr = prefs.getString(_prefLastSyncAt);
      final lastChecksum = prefs.getString(_prefLastChecksum);
      final email = prefs.getString(_prefConnectedEmail);

      state = state.copyWith(
        desktopClientId: cid,
        desktopClientSecret: csec,
        isConnected:
            (credsJson != null && credsJson.isNotEmpty) || (email != null && email.isNotEmpty),
        connectedEmail: email,
        lastSyncedAt: lastSyncStr != null ? DateTime.tryParse(lastSyncStr) : null,
        lastSyncedChecksum: lastChecksum,
      );
    } catch (_) {
      // Ignore secure-storage platform errors during startup/headless runs.
    }
  }

  /// Saves Google Cloud OAuth Client credentials used on Windows Desktop loopback login.
  Future<void> saveOAuthConfiguration({
    required String clientId,
    required String clientSecret,
  }) async {
    await _secure.write(key: _secClientId, value: clientId.trim());
    await _secure.write(key: _secClientSecret, value: clientSecret.trim());
    state = state.copyWith(
      desktopClientId: clientId.trim(),
      desktopClientSecret: clientSecret.trim(),
      lastMessage: 'تم حفظ بيانات الربط السحابي بنجاح',
    );
  }

  /// Signs in to Google Drive interactively on Android or Windows Desktop.
  Future<void> connectGoogleAccount() async {
    state = state.copyWith(isBusy: true);
    try {
      final client = await _acquireAuthenticatedClient(interactive: true);
      if (client == null) {
        throw StateError('تعذر إتمام تسجيل الدخول إلى حساب Google');
      }
      String? accountEmail = state.connectedEmail;
      try {
        final driveApi = drive.DriveApi(client);
        final about = await driveApi.about.get($fields: 'user(emailAddress,displayName)');
        accountEmail = about.user?.emailAddress ?? about.user?.displayName ?? 'متصل';
        final prefs = ref.read(sharedPreferencesProvider);
        await prefs.setString(_prefConnectedEmail, accountEmail);
      } finally {
        client.close();
      }
      state = state.copyWith(
        isConnected: true,
        connectedEmail: accountEmail,
        lastMessage: 'تم ربط حساب Google Drive بنجاح',
      );
      await refreshRemoteBackups();
    } finally {
      state = state.copyWith(isBusy: false);
    }
  }

  Future<void> disconnectAccount() async {
    await _secure.delete(key: _secCredentialsJson);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_prefConnectedEmail);
    if (!_isDesktop) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    state = state.copyWith(
      isConnected: false,
      connectedEmail: '',
      remoteBackups: const [],
      lastMessage: 'تم فك ارتباط حساب Google Drive',
    );
  }

  Future<gapis.AuthClient?> _acquireAuthenticatedClient({required bool interactive}) async {
    if (_isDesktop) {
      final clientId = (await _secure.read(key: _secClientId) ?? '').trim();
      final clientSecret = (await _secure.read(key: _secClientSecret) ?? '').trim();
      if (clientId.isEmpty) {
        return null;
      }

      final idObj = gapis.ClientId(clientId, clientSecret);
      final savedJson = await _secure.read(key: _secCredentialsJson);
      if (savedJson != null && savedJson.isNotEmpty) {
        try {
          final map = jsonDecode(savedJson) as Map<String, dynamic>;
          final creds = gapis.AccessCredentials.fromJson(map);
          if (creds.refreshToken != null) {
            final httpClient = http.Client();
            final autoClient = gapis.autoRefreshingClient(idObj, creds, httpClient);
            return autoClient;
          }
        } catch (_) {
          // Fall through to interactive consent if token invalid/corrupted.
        }
      }

      if (!interactive) return null;

      final authClient = await gapis.clientViaUserConsent(
        idObj,
        _scopes,
        (url) async {
          final uri = Uri.parse(url);
          if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            throw StateError('تعذر فتح المتصفح لإتمام المصادقة: $url');
          }
        },
      );

      await _secure.write(
        key: _secCredentialsJson,
        value: jsonEncode(authClient.credentials.toJson()),
      );
      return authClient;
    }

    // Android / Mobile path using google_sign_in 7.x
    if (!_mobileSignInInitialized) {
      await GoogleSignIn.instance.initialize();
      _mobileSignInInitialized = true;
    }

    GoogleSignInAccount? account = await GoogleSignIn.instance.attemptLightweightAuthentication();
    if (account == null) {
      if (!interactive) return null;
      account = await GoogleSignIn.instance.authenticate();
    }

    var authz = await account.authorizationClient.authorizationForScopes(_scopes);
    if (authz == null) {
      if (!interactive) return null;
      authz = await account.authorizationClient.authorizeScopes(_scopes);
    }

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefConnectedEmail, account.email);
    state = state.copyWith(isConnected: true, connectedEmail: account.email);
    return authz.authClient(scopes: _scopes);
  }

  Future<String> _getOrCreateBackupFolderId(drive.DriveApi api) async {
    final res = await api.files.list(
      q: "name = '$_backupFolderName' and mimeType = 'application/vnd.google-apps.folder' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    );
    final existing = res.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      return existing.first.id!;
    }
    final folder = drive.File()
      ..name = _backupFolderName
      ..mimeType = 'application/vnd.google-apps.folder';
    final created = await api.files.create(folder, $fields: 'id');
    return created.id!;
  }

  /// Lists up to 15 newest backup archives inside `'TERS Factory Backups'`.
  Future<List<RemoteBackupItem>> refreshRemoteBackups() async {
    final client = await _acquireAuthenticatedClient(interactive: false);
    if (client == null) return const [];
    try {
      final api = drive.DriveApi(client);
      final folderId = await _getOrCreateBackupFolderId(api);
      final res = await api.files.list(
        q: "'$folderId' in parents and trashed = false",
        orderBy: 'modifiedTime desc',
        pageSize: 15,
        $fields: 'files(id, name, modifiedTime, size, appProperties)',
      );

      final items = (res.files ?? []).map((f) {
        final props = f.appProperties ?? const <String, String>{};
        return RemoteBackupItem(
          fileId: f.id ?? '',
          name: f.name ?? 'backup.zip',
          modifiedTime: (f.modifiedTime ?? DateTime.now()).toLocal(),
          sizeBytes: int.tryParse(f.size ?? '0') ?? 0,
          checksum: props['checksum'],
          factoryName: props['factoryName'],
          imageCount: int.tryParse(props['imageCount'] ?? ''),
        );
      }).toList();

      state = state.copyWith(remoteBackups: items);
      return items;
    } finally {
      client.close();
    }
  }

  /// Performs one-click smart sync with Google Drive:
  /// - Checks credentials/connection
  /// - Compares local SQLite checksum with newest cloud snapshot
  /// - Detects remote-newer conflicts unless [forceUpload] is true
  /// - Uploads compressed DB + `uploads/*` images + `manifest.json`
  Future<SyncOperationResult> oneClickSync({bool forceUpload = false}) async {
    if (_isDesktop && state.desktopClientId.trim().isEmpty) {
      return const SyncOperationResult(
        status: SyncOutcomeStatus.needsConfiguration,
        message: 'يرجى إعداد بيانات Google Drive OAuth (Client ID) أولاً من مركز المزامنة.',
      );
    }

    state = state.copyWith(isBusy: true);
    try {
      final client = await _acquireAuthenticatedClient(interactive: true);
      if (client == null) {
        return const SyncOperationResult(
          status: SyncOutcomeStatus.needsConfiguration,
          message: 'يرجى ربط حساب Google Drive أولاً.',
        );
      }

      try {
        final db = ref.read(databaseProvider);
        final localState = await BackupRestoreService.readCurrentLocalState(db);
        final api = drive.DriveApi(client);
        final folderId = await _getOrCreateBackupFolderId(api);

        final existingList = await api.files.list(
          q: "'$folderId' in parents and trashed = false",
          orderBy: 'modifiedTime desc',
          pageSize: 15,
          $fields: 'files(id, name, modifiedTime, size, appProperties)',
        );
        final files = existingList.files ?? [];
        RemoteBackupItem? latestRemote;
        if (files.isNotEmpty) {
          final f = files.first;
          final props = f.appProperties ?? const <String, String>{};
          latestRemote = RemoteBackupItem(
            fileId: f.id ?? '',
            name: f.name ?? 'backup.zip',
            modifiedTime: (f.modifiedTime ?? DateTime.now()).toLocal(),
            sizeBytes: int.tryParse(f.size ?? '0') ?? 0,
            checksum: props['checksum'],
            factoryName: props['factoryName'],
            imageCount: int.tryParse(props['imageCount'] ?? ''),
          );
        }

        if (!forceUpload && latestRemote != null) {
          if (latestRemote.checksum == localState.dbChecksumSha256) {
            final now = DateTime.now();
            await _recordLocalSyncStamp(now, localState.dbChecksumSha256);
            state = state.copyWith(
              isConnected: true,
              lastSyncedAt: now,
              lastSyncedChecksum: localState.dbChecksumSha256,
              lastMessage: 'البيانات متطابقة ومزامنة بالفعل مع Google Drive',
            );
            return SyncOperationResult(
              status: SyncOutcomeStatus.alreadySynced,
              message: 'بياناتك متطابقة ومحدثة بالفعل على Google Drive.',
              remoteBackup: latestRemote,
              localManifest: localState,
            );
          }

          if (state.lastSyncedAt != null &&
              latestRemote.modifiedTime.isAfter(state.lastSyncedAt!)) {
            return SyncOperationResult(
              status: SyncOutcomeStatus.conflictDetected,
              message: 'توجد نسخة أحدث على Google Drive تختلف عن النسخة المحلية.',
              remoteBackup: latestRemote,
              localManifest: localState,
            );
          }
        }

        // Build complete ZIP archive and upload to Drive
        final bundle = await BackupRestoreService.createBackupBundle(db);
        final driveFile = drive.File()
          ..name = bundle.suggestedFileName
          ..parents = [folderId]
          ..description = 'TERS Factory ERP Full Backup (${bundle.manifest.factoryName})'
          ..appProperties = <String, String>{
            'checksum': bundle.manifest.dbChecksumSha256,
            'factoryName': bundle.manifest.factoryName,
            'imageCount': '${bundle.manifest.imageCount}',
            'createdAtUtc': bundle.manifest.createdAtUtc.toIso8601String(),
          };

        final media = drive.Media(
          Stream<List<int>>.value(bundle.zipBytes),
          bundle.zipBytes.length,
          contentType: 'application/zip',
        );
        await api.files.create(driveFile, uploadMedia: media, $fields: 'id');

        // Keep newest 10 cloud snapshots cleanly
        if (files.length >= 10) {
          for (final old in files.skip(9)) {
            if (old.id != null) {
              try {
                await api.files.delete(old.id!);
              } catch (_) {}
            }
          }
        }

        final now = DateTime.now();
        await _recordLocalSyncStamp(now, bundle.manifest.dbChecksumSha256);
        await ref
            .read(settingsRepositoryProvider)
            .logSyncEvent(
              action: 'upload_sync',
              provider: 'google_drive',
              status: 'success',
              fileName: bundle.suggestedFileName,
              checksum: bundle.manifest.dbChecksumSha256,
              details: 'رفع نسخة شاملة (${bundle.manifest.imageCount} صورة)',
            );

        state = state.copyWith(
          isConnected: true,
          lastSyncedAt: now,
          lastSyncedChecksum: bundle.manifest.dbChecksumSha256,
          lastMessage: 'تمت المزامنة بنجاح إلى Google Drive',
        );
        await refreshRemoteBackups();

        return SyncOperationResult(
          status: SyncOutcomeStatus.uploaded,
          message: 'تم رفع النسخة الشاملة (${bundle.suggestedFileName}) إلى Google Drive بنجاح.',
          localManifest: bundle.manifest,
        );
      } finally {
        client.close();
      }
    } catch (e) {
      return SyncOperationResult(
        status: SyncOutcomeStatus.error,
        message: 'خطأ أثناء المزامنة: $e',
      );
    } finally {
      state = state.copyWith(isBusy: false);
    }
  }

  /// Downloads [remoteItem] from Google Drive and restores database + images locally.
  Future<SyncOperationResult> downloadAndRestoreRemoteBackup(
    WidgetRef refForRestore,
    RemoteBackupItem remoteItem,
  ) async {
    state = state.copyWith(isBusy: true);
    try {
      final client = await _acquireAuthenticatedClient(interactive: true);
      if (client == null) {
        return const SyncOperationResult(
          status: SyncOutcomeStatus.needsConfiguration,
          message: 'يرجى تسجيل الدخول لحساب Google Drive أولاً.',
        );
      }

      try {
        final api = drive.DriveApi(client);
        final media =
            await api.files.get(
                  remoteItem.fileId,
                  downloadOptions: drive.DownloadOptions.fullMedia,
                )
                as drive.Media;

        final bytesBuilder = BytesBuilder(copy: false);
        await for (final chunk in media.stream) {
          bytesBuilder.add(chunk);
        }
        final zipBytes = bytesBuilder.toBytes();

        final restoredManifest = await BackupRestoreService.restoreFromBackupZip(
          refForRestore,
          zipBytes,
          providerLabel: 'google_drive',
          fileName: remoteItem.name,
        );

        final now = DateTime.now();
        await _recordLocalSyncStamp(
          now,
          restoredManifest?.dbChecksumSha256 ?? remoteItem.checksum ?? '',
        );

        state = state.copyWith(
          lastSyncedAt: now,
          lastSyncedChecksum: restoredManifest?.dbChecksumSha256 ?? remoteItem.checksum,
          lastMessage: 'تمت استعادة النسخة السحابية بنجاح',
        );
        return SyncOperationResult(
          status: SyncOutcomeStatus.restored,
          message: 'تم تنزيل واستعادة نسخة ${remoteItem.name} بنجاح.',
          remoteBackup: remoteItem,
          localManifest: restoredManifest,
        );
      } finally {
        client.close();
      }
    } catch (e) {
      return SyncOperationResult(
        status: SyncOutcomeStatus.error,
        message: 'فشل تنزيل النسخة السحابية: $e',
      );
    } finally {
      state = state.copyWith(isBusy: false);
    }
  }

  Future<void> _recordLocalSyncStamp(DateTime at, String checksum) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefLastSyncAt, at.toIso8601String());
    await prefs.setString(_prefLastChecksum, checksum);
  }
}

final googleDriveSyncProvider = NotifierProvider<GoogleDriveSyncController, GoogleDriveSyncState>(
  GoogleDriveSyncController.new,
);
