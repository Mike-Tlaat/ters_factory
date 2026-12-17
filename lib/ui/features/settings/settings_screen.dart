import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/backup_restore_service.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/sql_dump_importer.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/custom_theme_studio.dart';

/// Unified Enterprise Settings Hub: General, Modules, Themes Studio, Security, and SQL/Backup Importer.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _factoryNameCtrl = TextEditingController();
  final _prodCheckInCtrl = TextEditingController();
  final _regCheckInCtrl = TextEditingController();

  // Secondary invoice protection password
  final _currInvPassCtrl = TextEditingController();
  final _newInvPassCtrl = TextEditingController();

  String? _logoPath;
  Set<String> _enabledModules = kAllModuleKeys.toSet();
  bool _initializedFromDb = false;
  bool _busy = false;

  static const Map<String, String> _moduleLabels = <String, String>{
    'raw_materials': 'المواد الخام والمخزن',
    'employees': 'العمال والموظفين',
    'attendance': 'الحضور والانصراف',
    'deduction_requests_manager': 'أذونات خصم الساعات',
    'production_attendance_rules': 'قواعد مواعيد الحضور',
    'products': 'المنتجات الجاهزة',
    'sold_products': 'فواتير المبيعات (عادية وخاصة)',
    'salaries': 'كشوفات الرواتب',
    'reports': 'تقارير دفع العمال',
    'daily_expenses': 'المصروفات اليومية والخزينة',
    'factories': 'إدارة المصانع والتصنيع',
    'employee_advances': 'سلف العمال',
    'supplier_advances': 'سلف الموردين',
    'debts_and_receivables': 'الديون والمستحقات الموحدة',
    'regular_employees': 'العمال المنتظمين (إظهار)',
    'overall_summary': 'الملخص الإجمالي الشامل',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _factoryNameCtrl.dispose();
    _prodCheckInCtrl.dispose();
    _regCheckInCtrl.dispose();
    _currInvPassCtrl.dispose();
    _newInvPassCtrl.dispose();
    super.dispose();
  }

  void _syncFromSettings(SettingRecord s) {
    if (_initializedFromDb) return;
    _factoryNameCtrl.text = s.factoryName;
    _prodCheckInCtrl.text = s.productionRequiredCheckIn ?? '';
    _regCheckInCtrl.text = s.regularRequiredCheckIn ?? '';
    _logoPath = s.logo;
    if (s.modulesEnabled != null && s.modulesEnabled!.trim().isNotEmpty) {
      _enabledModules = s.modulesEnabled!
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
    }
    _initializedFromDb = true;
  }

  Future<void> _pickLogo() async {
    try {
      final res = await FilePicker.pickFile(type: FileType.image);
      if (res == null || res.path == null) return;
      final stored = await ImageStorageService.saveImageFile(
        File(res.path!),
        category: 'logo',
      );
      if (mounted) setState(() => _logoPath = stored);
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر تحميل الشعار: $e', isError: true);
    }
  }

  Future<void> _saveGeneralSettings() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .updateSettings(
            factoryName: _factoryNameCtrl.text,
            logo: _logoPath,
            productionRequiredCheckIn: _prodCheckInCtrl.text,
            regularRequiredCheckIn: _regCheckInCtrl.text,
            enabledModules: _enabledModules.toList(),
          );
      if (mounted) showAppToast(context, message: 'تم حفظ إعدادات المصنع والوحدات بنجاح');
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر حفظ الإعدادات: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeInvoicePassword() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .updateInvoicePassword(
            currentPassword: _currInvPassCtrl.text,
            newPassword: _newInvPassCtrl.text,
          );
      _currInvPassCtrl.clear();
      _newInvPassCtrl.clear();
      if (mounted) showAppToast(context, message: 'تم تغيير كلمة مرور الفواتير بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: e.toString().replaceFirst('Bad state: ', ''), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importMySqlDump() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['sql'],
    );
    if (picked == null || picked.path == null) return;
    if (!mounted) return;
    final confirmed = await showConfirmActionDialog(
      context,
      title: 'استيراد نسخة MySQL (.sql)',
      message: 'سيتم استبدال بيانات الجداول الموجودة ببيانات ملف SQL المختار. هل تريد المتابعة؟',
      isDanger: true,
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      final sqlText = await File(picked.path!).readAsString();
      final db = ref.read(databaseProvider);
      final report = await SqlDumpImporter.importMySqlDump(db: db, sqlContent: sqlText);
      _initializedFromDb = false;
      if (mounted) {
        showAppToast(
          context,
          message:
              'تم استيراد ${report.totalImportedRows} سجل عبر ${report.tableRowCounts.length} جدول بنجاح',
        );
      }
    } catch (e) {
      if (mounted) showAppToast(context, message: 'فشل الاستيراد: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportLocalZip() async {
    setState(() => _busy = true);
    try {
      final bundle = await BackupRestoreService.createBackupBundle(ref.read(databaseProvider));
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'حفظ نسخة احتياطية كاملة (.zip)',
        fileName: bundle.suggestedFileName,
        bytes: bundle.zipBytes,
        mimeType: 'application/zip',
      );
      if (savedUri != null && mounted) {
        showAppToast(context, message: 'تم حفظ النسخة الاحتياطية بنجاح');
      }
    } catch (e) {
      if (mounted) showAppToast(context, message: 'فشل إنشاء النسخة: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreLocalZip() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip', 'tersbak'],
    );
    if (picked == null || picked.path == null) return;
    final bytes = await File(picked.path!).readAsBytes();
    final manifest = BackupRestoreService.inspectBackupZip(bytes);
    if (!mounted) return;
    final ok = await showConfirmActionDialog(
      context,
      title: 'استعادة نسخة احتياطية',
      message: manifest != null
          ? 'المصنع: ${manifest.factoryName}\nالصور المرفقة: ${manifest.imageCount}\nسيتم أخذ نسخة أمان أولاً ثم الاستعادة.'
          : 'استعادة قاعدة البيانات والصور من هذا الملف؟',
      isDanger: true,
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      await BackupRestoreService.restoreFromBackupZip(
        ref,
        bytes,
        fileName: picked.name,
      );
      _initializedFromDb = false;
      if (mounted) showAppToast(context, message: 'تمت استعادة البيانات والصور بنجاح');
    } catch (e) {
      if (mounted) showAppToast(context, message: 'فشل الاستعادة: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingAsync = ref.watch(settingsStreamProvider);
    final setting = settingAsync.valueOrNull;
    if (setting != null) {
      _syncFromSettings(setting);
    }

    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.tune), text: 'الإعدادات والوحدات'),
              Tab(icon: Icon(Icons.palette_outlined), text: 'الثيمات والألوان'),
              Tab(icon: Icon(Icons.security_rounded), text: 'الأمان وكلمات المرور'),
              Tab(icon: Icon(Icons.storage_rounded), text: 'النسخ الاحتياطي و SQL'),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: General & Modules
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'بيانات المصنع وقواعد الحضور',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              children: [
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 280),
                                  child: TextField(
                                    controller: _factoryNameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'اسم المصنع',
                                      prefixIcon: Icon(Icons.factory_outlined),
                                    ),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 240),
                                  child: TextField(
                                    controller: _prodCheckInCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'حضور الإنتاج الإلزامي (HH:mm:ss)',
                                      hintText: '08:00:00',
                                      prefixIcon: Icon(Icons.access_time),
                                    ),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 240),
                                  child: TextField(
                                    controller: _regCheckInCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'حضور العادي الإلزامي (HH:mm:ss)',
                                      hintText: '08:00:00',
                                      prefixIcon: Icon(Icons.schedule),
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _pickLogo,
                                  icon: const Icon(Icons.image_outlined),
                                  label: Text(
                                    _logoPath == null ? 'تحديد شعار مخصص' : 'تغيير الشعار',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الوحدات والأقسام المفعلة (${_enabledModules.length}/${kAllModuleKeys.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: kAllModuleKeys.map((key) {
                                final enabled = _enabledModules.contains(key);
                                return SizedBox(
                                  width: 270,
                                  child: SwitchListTile(
                                    dense: true,
                                    value: enabled,
                                    title: Text(_moduleLabels[key] ?? key),
                                    onChanged: (v) {
                                      setState(() {
                                        if (v) {
                                          _enabledModules.add(key);
                                        } else {
                                          _enabledModules.remove(key);
                                        }
                                      });
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _busy ? null : _saveGeneralSettings,
                              icon: const Icon(Icons.save_rounded),
                              label: const Text('حفظ كافة الإعدادات'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Tab 2: Theme Studio
              const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: ThemeStudioPanel(),
              ),

              // Tab 3: Security
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'أمان الحساب وكلمة المرور',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'قم بتحديث كلمة المرور لحماية بيانات النظام والمصنع.',
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => context.go('/settings/change-password'),
                                icon: const Icon(Icons.key),
                                label: const Text('أمان الحساب وكلمة المرور'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'كلمة مرور حماية الفواتير والعمليات الحساسة',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'الكلمة الافتراضية عند التثبيت الجديد: 12345',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _currInvPassCtrl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'كلمة مرور الفواتير الحالية',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _newInvPassCtrl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'كلمة مرور الفواتير الجديدة',
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _busy ? null : _changeInvoicePassword,
                                icon: const Icon(Icons.lock_outline),
                                label: const Text('تغيير كلمة مرور الفواتير'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Tab 4: SQL Import & Local ZIP Backup/Restore
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Icon(Icons.upload_file_rounded, size: 36),
                              const SizedBox(height: 8),
                              Text(
                                'استيراد بيانات من نسخة MySQL (.sql)',
                                style: Theme.of(context).textTheme.titleMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'استيراد مباشر لملفات phpMyAdmin / factory.sql القديمة لنقل كافة المصانع والعمال والفواتير إلى قاعدة البيانات المحلية.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _busy ? null : _importMySqlDump,
                                icon: const Icon(Icons.file_open_outlined),
                                label: const Text('اختيار ملف .sql واستيراده'),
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
                              const Icon(Icons.archive_rounded, size: 36),
                              const SizedBox(height: 8),
                              Text(
                                'نسخة احتياطية محلية شاملة (.zip)',
                                style: Theme.of(context).textTheme.titleMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'تصدير أو استعادة حزمة كاملة تحتوي على قاعدة البيانات وكافة صور المنتجات والفواتير والمصانع بدون إنترنت.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _busy ? null : _exportLocalZip,
                                    icon: const Icon(Icons.download_rounded),
                                    label: const Text('تصدير ZIP'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _busy ? null : _restoreLocalZip,
                                    icon: const Icon(Icons.restore_rounded),
                                    label: const Text('استعادة ZIP'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
