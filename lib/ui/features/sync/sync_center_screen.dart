import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/backup_restore_service.dart';
import '../../../data/services/google_drive_sync_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';

/// Shared helper to run One-Click Google Drive sync from anywhere (AppBar pill or Sync Center).
Future<void> triggerOneClickDriveSync(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onNeedsConfig,
}) async {
  final res = await ref.read(googleDriveSyncProvider.notifier).oneClickSync();
  if (!context.mounted) return;

  switch (res.status) {
    case SyncOutcomeStatus.needsConfiguration:
      showAppToast(context, message: res.message, isError: true);
      onNeedsConfig?.call();
    case SyncOutcomeStatus.uploaded:
    case SyncOutcomeStatus.alreadySynced:
    case SyncOutcomeStatus.restored:
      showAppToast(context, message: res.message);
    case SyncOutcomeStatus.error:
      showAppToast(context, message: res.message, isError: true);
    case SyncOutcomeStatus.conflictDetected:
      final remote = res.remoteBackup!;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تعارض مع نسخة أحدث على Google Drive'),
          content: Text(
            'النسخة السحابية: ${remote.name}\n'
            'تاريخ التعديل: ${AppFormatters.formatDateTime(remote.modifiedTime)}\n'
            'المصنع: ${remote.factoryName ?? "-"}\n\n'
            'اختر الإجراء المطلوب:',
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('إلغاء'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.of(ctx).pop('download'),
              child: const Text('استعادة النسخة السحابية'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('upload'),
              child: const Text('رفع النسخة المحلية الآن'),
            ),
          ],
        ),
      );
      if (choice == 'upload' && context.mounted) {
        final upRes = await ref
            .read(googleDriveSyncProvider.notifier)
            .oneClickSync(forceUpload: true);
        if (context.mounted) {
          showAppToast(
            context,
            message: upRes.message,
            isError: upRes.status == SyncOutcomeStatus.error,
          );
        }
      } else if (choice == 'download' && context.mounted) {
        final dlRes = await ref
            .read(googleDriveSyncProvider.notifier)
            .downloadAndRestoreRemoteBackup(ref, remote);
        if (context.mounted) {
          showAppToast(
            context,
            message: dlRes.message,
            isError: dlRes.status == SyncOutcomeStatus.error,
          );
        }
      }
    case SyncOutcomeStatus.idle:
      break;
  }
}

/// Top-level stream provider for backup & sync audit logs.
final syncLogsStreamProvider = StreamProvider<List<SyncLogRecord>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSyncLogs(),
);

/// Complete Google Drive Sync & Backup Center UI screen.
class SyncCenterScreen extends ConsumerStatefulWidget {
  const SyncCenterScreen({super.key});

  @override
  ConsumerState<SyncCenterScreen> createState() => _SyncCenterScreenState();
}

class _SyncCenterScreenState extends ConsumerState<SyncCenterScreen> {
  final _clientIdCtrl = TextEditingController();
  final _clientSecretCtrl = TextEditingController();
  bool _syncedControllers = false;

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    _clientSecretCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final syncState = ref.watch(googleDriveSyncProvider);
    final colors = context.erpColors;
    final logsAsync = ref.watch(syncLogsStreamProvider);

    if (!_syncedControllers &&
        (syncState.desktopClientId.isNotEmpty || syncState.desktopClientSecret.isNotEmpty)) {
      _clientIdCtrl.text = syncState.desktopClientId;
      _clientSecretCtrl.text = syncState.desktopClientSecret;
      _syncedControllers = true;
    }

    final bool isDesktop = !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top hero card with one-click action
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                spacing: 20,
                runSpacing: 16,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: colors.save.withValues(alpha: 0.14),
                        child: Icon(Icons.cloud_sync_rounded, color: colors.save, size: 32),
                      ),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'المزامنة الاحتياطية مع Google Drive',
                              style: Theme.of(
                                context,
                              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              syncState.isConnected
                                  ? 'الحساب المتصل: ${syncState.connectedEmail ?? "متصل"}'
                                  : 'غير مرتبط بحساب Google حتى الآن',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: syncState.isConnected ? colors.save : colors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (syncState.lastSyncedAt != null)
                              Text(
                                'آخر مزامنة: ${AppFormatters.formatDateTime(syncState.lastSyncedAt!)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: colors.save),
                        onPressed: syncState.isBusy
                            ? null
                            : () => triggerOneClickDriveSync(context, ref),
                        icon: syncState.isBusy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Theme.of(context).colorScheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.sync_rounded),
                        label: const Text('مزامنة سحابية بضغطة واحدة'),
                      ),
                      if (!syncState.isConnected)
                        OutlinedButton.icon(
                          onPressed: syncState.isBusy
                              ? null
                              : () async {
                                  try {
                                    await ref
                                        .read(googleDriveSyncProvider.notifier)
                                        .connectGoogleAccount();
                                    if (context.mounted) {
                                      showAppToast(
                                        context,
                                        message: 'تم ربط حساب Google Drive بنجاح',
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      showAppToast(
                                        context,
                                        message: e.toString(),
                                        isError: true,
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('ربط حساب Google'),
                        )
                      else ...[
                        OutlinedButton.icon(
                          onPressed: syncState.isBusy
                              ? null
                              : () => ref
                                    .read(googleDriveSyncProvider.notifier)
                                    .refreshRemoteBackups(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('تحديث القائمة السحابية'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: colors.danger),
                          onPressed: syncState.isBusy
                              ? null
                              : () =>
                                    ref.read(googleDriveSyncProvider.notifier).disconnectAccount(),
                          icon: const Icon(Icons.link_off_rounded),
                          label: const Text('فصل الحساب'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Configuration & Quick Local Zip cards
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              if (isDesktop)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'إعداد OAuth للكمبيوتر (Windows Desktop)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'أنشئ OAuth 2.0 Client ID من نوع Desktop App في Google Cloud Console وفعل Google Drive API ثم الصق البيانات هنا مرة واحدة:',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _clientIdCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Google OAuth Client ID',
                              prefixIcon: Icon(Icons.vpn_key_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _clientSecretCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Google OAuth Client Secret',
                              prefixIcon: Icon(Icons.password_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(googleDriveSyncProvider.notifier)
                                  .saveOAuthConfiguration(
                                    clientId: _clientIdCtrl.text,
                                    clientSecret: _clientSecretCtrl.text,
                                  );
                              if (context.mounted) {
                                showAppToast(context, message: 'تم حفظ بيانات OAuth بأمان');
                              }
                            },
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('حفظ بيانات الربط'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'تصدير واستعادة يدوية محلية (.zip)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'احفظ نسخة مضغوطة تضم قاعدة البيانات وكافة صور المصنع لنقلها يدوياً أو الاحتفاظ بها على فلاشة.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            try {
                              final bundle = await BackupRestoreService.createBackupBundle(
                                ref.read(databaseProvider),
                              );
                              final savedUri = await FilePicker.saveFile(
                                fileName: bundle.suggestedFileName,
                                bytes: bundle.zipBytes,
                                mimeType: 'application/zip',
                              );
                              if (savedUri != null && context.mounted) {
                                showAppToast(context, message: 'تم حفظ النسخة الاحتياطية بنجاح');
                              }
                            } catch (e) {
                              if (context.mounted) {
                                showAppToast(
                                  context,
                                  message: 'تعذر تصدير النسخة: $e',
                                  isError: true,
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('تصدير نسخة ZIP كاملة الآن'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final picked = await FilePicker.pickFile(
                                type: FileType.custom,
                                allowedExtensions: ['zip', 'tersbak'],
                              );
                              if (picked == null || picked.path == null) return;
                              final bytes = await File(picked.path!).readAsBytes();
                              if (!context.mounted) return;
                              final ok = await showConfirmActionDialog(
                                context,
                                title: 'تأكيد الاستعادة المحلية',
                                message:
                                    'سيتم استبدال البيانات والصور الحالية بمحتوى النسخة المختارة.',
                                isDanger: true,
                              );
                              if (!ok) return;
                              await BackupRestoreService.restoreFromBackupZip(
                                ref,
                                bytes,
                                fileName: picked.name,
                              );
                              if (context.mounted) {
                                showAppToast(context, message: 'تمت الاستعادة بنجاح');
                              }
                            } catch (e) {
                              if (context.mounted) {
                                showAppToast(context, message: 'تعذر الاستعادة: $e', isError: true);
                              }
                            }
                          },
                          icon: const Icon(Icons.restore_rounded),
                          label: const Text('استعادة من ملف ZIP'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Remote Cloud Snapshots
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'النسخ المحفوظة على Google Drive (مجلد TERS Factory Backups)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  if (syncState.remoteBackups.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          'لا توجد نسخ سحابية محملة بعد — اضغط "مزامنة سحابية" أو "تحديث"',
                        ),
                      ),
                    )
                  else
                    ...syncState.remoteBackups.map(
                      (item) => ListTile(
                        leading: const Icon(Icons.folder_zip_rounded),
                        title: Text(item.name),
                        subtitle: Text(
                          'التاريخ: ${AppFormatters.formatDateTime(item.modifiedTime)} • '
                          'الحجم: ${(item.sizeBytes / 1024).toStringAsFixed(1)} KB'
                          '${item.imageCount != null ? " • ${item.imageCount} صورة" : ""}',
                        ),
                        trailing: FilledButton.tonalIcon(
                          onPressed: syncState.isBusy
                              ? null
                              : () async {
                                  final ok = await showConfirmActionDialog(
                                    context,
                                    title: 'استعادة نسخة من السحابة',
                                    message:
                                        'استبدال قاعدة البيانات والصور الحالية بالنسخة ${item.name}؟',
                                    isDanger: true,
                                  );
                                  if (!ok || !context.mounted) return;
                                  final r = await ref
                                      .read(googleDriveSyncProvider.notifier)
                                      .downloadAndRestoreRemoteBackup(ref, item);
                                  if (context.mounted) {
                                    showAppToast(
                                      context,
                                      message: r.message,
                                      isError: r.status == SyncOutcomeStatus.error,
                                    );
                                  }
                                },
                          icon: const Icon(Icons.cloud_download_rounded),
                          label: const Text('استعادة'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Local sync audit logs
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سجل عمليات المزامنة والاستعادة',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  logsAsync.when(
                    data: (logs) => logs.isEmpty
                        ? const Text('لا توجد عمليات مسجلة بعد')
                        : Column(
                            children: logs
                                .take(10)
                                .map(
                                  (l) => ListTile(
                                    dense: true,
                                    leading: Icon(
                                      l.action == 'restore'
                                          ? Icons.restore
                                          : Icons.cloud_upload_outlined,
                                    ),
                                    title: Text(
                                      '${l.action} (${l.provider}) - ${l.fileName ?? ""}',
                                    ),
                                    subtitle: Text('${l.details ?? ""} • ${l.createdAt}'),
                                  ),
                                )
                                .toList(),
                          ),
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('خطأ: $e'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
