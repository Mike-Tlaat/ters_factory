import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'hr_forms.dart';

/// Complete Attendance management, Excel `.xlsx` biometric import, and Paid Leaves tab.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key, this.standaloneTab});

  final int? standaloneTab;

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  late DateTime _start;
  late DateTime _end;
  String _search = '';

  @override
  void initState() {
    super.initState();
    final b = AppFormatters.monthBounds(DateTime.now());
    _start = b.start;
    _end = b.end;
    _tabCtrl = TabController(length: 2, initialIndex: widget.standaloneTab ?? 0, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAttendanceForm(
    List<EmployeeRecord> employees, {
    AttendanceRecord? existing,
  }) async {
    if (employees.isEmpty) {
      showAppToast(context, message: 'يرجى إضافة موظف واحد على الأقل أولاً', isError: true);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => AttendanceFormPage(
          employees: employees,
          existing: existing,
        ),
      ),
    );
  }

  Future<void> _importExcelFile(List<EmployeeRecord> employees) async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (picked == null || picked.path == null) return;

      final bytes = await File(picked.path!).readAsBytes();
      final decoder = SpreadsheetDecoder.decodeBytes(bytes);
      if (decoder.tables.isEmpty) {
        if (mounted) showAppToast(context, message: 'ملف Excel فارغ', isError: true);
        return;
      }

      final sheet = decoder.tables.values.first;
      final empById = {for (final e in employees) e.id.toUpperCase(): e};
      final DateTime fallbackDate = DateTime.now();

      final parsedRows = <({String empId, DateTime checkIn, DateTime? checkOut})>[];
      for (int r = 0; r < sheet.rows.length; r++) {
        final row = sheet.rows[r];
        if (row.isEmpty) continue;
        final col0 = (row[0]?.toString() ?? '').trim().toUpperCase();
        if (!empById.containsKey(col0)) continue;
        final inRaw = row.length > 1 ? row[1]?.toString() : null;
        final outRaw = row.length > 2 ? row[2]?.toString() : null;
        final inDt = AppFormatters.parseFlexibleDateTime(inRaw, fallbackDate: fallbackDate);
        if (inDt == null) continue;
        final outDt = AppFormatters.parseFlexibleDateTime(outRaw, fallbackDate: inDt);
        parsedRows.add((empId: col0, checkIn: inDt, checkOut: outDt));
      }

      if (!mounted) return;
      final ok = await showConfirmActionDialog(
        context,
        title: 'استيراد ملف البصمة (.xlsx)',
        message:
            'تم العثور على ${parsedRows.length} سجل حضور صالح. هل تريد استيرادها وحساب التأخير والإضافي؟',
      );
      if (!ok) return;

      final hrRepo = ref.read(hrRepositoryProvider);
      for (final item in parsedRows) {
        await hrRepo.saveAttendance(
          employeeId: item.empId,
          checkIn: item.checkIn,
          checkOut: item.checkOut,
        );
      }
      if (mounted) showAppToast(context, message: 'تم استيراد ${parsedRows.length} سجل حضور بنجاح');
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر قراءة ملف Excel: $e', isError: true);
    }
  }

  Future<void> _showPaidLeaveDialog(List<EmployeeRecord> employees) async {
    if (employees.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => PaidLeaveFormPage(employees: employees),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hrRepo = ref.watch(hrRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<EmployeeRecord>>(
      stream: hrRepo.watchActiveEmployees(),
      builder: (context, empSnap) {
        if (empSnap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل قائمة العمال: ${empSnap.error}',
            onRetry: () => setState(() {}),
          );
        }
        final employees = empSnap.data ?? const [];
        final empNames = {for (final e in employees) e.id: e.name};

        return StreamBuilder<List<AttendanceRecord>>(
          stream: hrRepo.watchAttendanceInRange(_start, _end),
          builder: (context, attSnap) {
            if (attSnap.hasError) {
              return ErrorView(
                message: 'تعذر تحميل سجل الحضور: ${attSnap.error}',
                onRetry: () => setState(() {}),
              );
            }
            if ((empSnap.connectionState == ConnectionState.waiting && !empSnap.hasData) ||
                (attSnap.connectionState == ConnectionState.waiting && !attSnap.hasData)) {
              return const LoadingView(message: 'جاري تحميل سجل الحضور...');
            }
            final allRecords = (attSnap.data ?? const []).where((a) {
              final name = empNames[a.employeeId] ?? '';
              return ArabicNormalizer.containsNormalized(name, _search) ||
                  (a.employeeId ?? '').toLowerCase().contains(_search.toLowerCase());
            }).toList();

            final presentRows = allRecords.where((r) => r.attendanceType != 'paid_leave').toList();
            final paidLeaveRows = allRecords
                .where((r) => r.attendanceType == 'paid_leave')
                .toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  child: DateRangeBar(
                    startDate: _start,
                    endDate: _end,
                    searchHint: 'ابحث بكود أو اسم العامل...',
                    onSearchChanged: (v) => setState(() => _search = v),
                    onRangeChanged: (s, e) => setState(() {
                      _start = s;
                      _end = e;
                    }),
                    extraActions: [
                      PrimaryButton(
                        label: 'تسجيل حضور',
                        icon: Icons.add_alarm,
                        backgroundColor: colors.add,
                        onPressed: () => _showAttendanceForm(employees),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'أدوات الحضور',
                        onSelected: (action) {
                          if (action == 'excel') {
                            _importExcelFile(employees);
                          } else if (action == 'leave') {
                            _showPaidLeaveDialog(employees);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'excel',
                            child: ListTile(
                              leading: Icon(Icons.table_view_rounded),
                              title: Text('استيراد Excel (.xlsx)'),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          PopupMenuItem(
                            value: 'leave',
                            child: ListTile(
                              leading: Icon(Icons.beach_access_outlined),
                              title: Text('منح إجازة مدفوعة'),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ],
                        child: const IgnorePointer(
                          child: OutlinedButton(
                            onPressed: null,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.more_horiz_rounded, size: 18),
                                SizedBox(width: AppSpacing.xxs),
                                Text('المزيد'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Material(
                  child: widget.standaloneTab == null
                      ? Material(
                          color: Theme.of(context).colorScheme.surface,
                          child: TabBar(
                            controller: _tabCtrl,
                            onTap: (index) => context.go(
                              index == 0 ? '/attendance' : '/attendance/paid-leaves',
                            ),
                            tabs: [
                              Tab(text: 'سجل الحضور الفعلي (${presentRows.length})'),
                              Tab(text: 'الإجازات مدفوعة الأجر (${paidLeaveRows.length})'),
                            ],
                          ),
                        )
                      : Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => context.go('/attendance'),
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('رجوع لسجل الحضور'),
                          ),
                        ),
                ),
                if (widget.standaloneTab == null) const Divider(height: 1),
                Expanded(
                  child: TabBarView(
                    controller: _tabCtrl,
                    physics: widget.standaloneTab == null
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    children: [
                      SingleChildScrollView(
                        padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                        child: EnterpriseDataTable<AttendanceRecord>(
                          items: presentRows,
                          emptyIcon: Icons.fingerprint_rounded,
                          emptyMessage: 'لا توجد سجلات حضور في هذه الفترة',
                          mobileCardBuilder: (ctx, a) => AppCard(
                            compact: true,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${a.employeeId ?? "-"} - ${empNames[a.employeeId] ?? "محذوف"}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(ctx).textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                '${a.date.length >= 10 ? a.date.substring(0, 10) : a.date} • إضافي ${AppFormatters.formatNumber(a.overtimeHours)}س • تأخير ${AppFormatters.formatNumber(a.lateHours)}س',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') {
                                    await _showAttendanceForm(employees, existing: a);
                                  } else if (action == 'delete') {
                                    final ok = await showConfirmActionDialog(
                                      ctx,
                                      title: 'حذف حضور',
                                      message: 'هل تريد حذف سجل الحضور؟',
                                      isDanger: true,
                                    );
                                    if (ok) await hrRepo.deleteAttendance(a.id);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('تعديل')),
                                  PopupMenuItem(value: 'delete', child: Text('حذف')),
                                ],
                              ),
                            ),
                          ),
                          columns: [
                            EnterpriseColumn(
                              label: 'العامل',
                              cellBuilder: (_, a) => Text(
                                '${a.employeeId ?? "-"} - ${empNames[a.employeeId] ?? "محذوف"}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'التاريخ',
                              cellBuilder: (_, a) =>
                                  Text(a.date.length >= 10 ? a.date.substring(0, 10) : a.date),
                            ),
                            EnterpriseColumn(
                              label: 'حضور',
                              cellBuilder: (_, a) => Text(
                                AppFormatters.formatTime12hArabic(
                                  AppFormatters.parseFlexibleDateTime(a.checkIn),
                                ),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'انصراف',
                              cellBuilder: (_, a) => Text(
                                a.checkIn == a.checkOut
                                    ? 'بدون بصمة'
                                    : AppFormatters.formatTime12hArabic(
                                        AppFormatters.parseFlexibleDateTime(a.checkOut),
                                      ),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'إضافي (س)',
                              numeric: true,
                              cellBuilder: (_, a) => Text(
                                AppFormatters.formatNumber(a.overtimeHours),
                                style: TextStyle(color: colors.save, fontWeight: FontWeight.bold),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'تأخير (س)',
                              numeric: true,
                              cellBuilder: (_, a) => Text(
                                AppFormatters.formatNumber(a.lateHours),
                                style: TextStyle(color: colors.danger, fontWeight: FontWeight.bold),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'إجراءات',
                              cellBuilder: (ctx, a) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined, color: colors.edit),
                                    onPressed: () => _showAttendanceForm(employees, existing: a),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline, color: colors.danger),
                                    onPressed: () async {
                                      final ok = await showConfirmActionDialog(
                                        ctx,
                                        title: 'حذف حضور',
                                        message: 'هل تريد حذف سجل الحضور؟',
                                        isDanger: true,
                                      );
                                      if (ok) await hrRepo.deleteAttendance(a.id);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: EnterpriseDataTable<AttendanceRecord>(
                          items: paidLeaveRows,
                          columns: [
                            EnterpriseColumn(
                              label: 'العامل',
                              cellBuilder: (_, a) => Text(
                                '${a.employeeId ?? "-"} - ${empNames[a.employeeId] ?? "-"}',
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'تاريخ الإجازة',
                              cellBuilder: (_, a) =>
                                  Text(a.date.length >= 10 ? a.date.substring(0, 10) : a.date),
                            ),
                            EnterpriseColumn(
                              label: 'الحالة',
                              cellBuilder: (_, _) => Chip(
                                label: const Text('إجازة مدفوعة الأجر'),
                                backgroundColor: colors.save.withValues(alpha: 0.14),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'حذف',
                              cellBuilder: (ctx, a) => IconButton(
                                icon: Icon(Icons.delete_outline, color: colors.danger),
                                onPressed: () => hrRepo.deleteAttendance(a.id),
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
          },
        );
      },
    );
  }
}

/// Manages hourly deduction/permission requests (`deduction_requests_manager` / `deduct_hours`).
class DeductionRequestsScreen extends ConsumerWidget {
  const DeductionRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hrRepo = ref.watch(hrRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<EmployeeRecord>>(
      stream: hrRepo.watchActiveEmployees(),
      builder: (context, empSnap) {
        final emps = empSnap.data ?? const [];
        final empNames = {for (final e in emps) e.id: e.name};

        return StreamBuilder<List<DeductionRequestRecord>>(
          stream: hrRepo.watchDeductionRequests(),
          builder: (context, reqSnap) {
            final list = reqSnap.data ?? const [];

            Future<void> openForm({DeductionRequestRecord? existing}) async {
              if (emps.isEmpty) return;
              await Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => DeductionRequestFormPage(
                    employees: emps,
                    existing: existing,
                  ),
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            'إجمالي أذونات الاستئذان المسجلة: ${list.length}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: colors.add),
                            onPressed: () => openForm(),
                            icon: const Icon(Icons.add),
                            label: const Text('تسجيل إذن خصم'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  EnterpriseDataTable<DeductionRequestRecord>(
                    items: list,
                    columns: [
                      EnterpriseColumn(
                        label: 'العامل',
                        cellBuilder: (_, r) =>
                            Text('${r.employeeId} - ${empNames[r.employeeId] ?? "-"}'),
                      ),
                      EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, r) => Text(r.date)),
                      EnterpriseColumn(label: 'من', cellBuilder: (_, r) => Text(r.deductFrom)),
                      EnterpriseColumn(label: 'إلى', cellBuilder: (_, r) => Text(r.deductTo)),
                      EnterpriseColumn(
                        label: 'الساعات المخصومة',
                        numeric: true,
                        cellBuilder: (_, r) => Text(
                          '${AppFormatters.formatNumber(r.deductedHours)} س',
                          style: TextStyle(color: colors.danger, fontWeight: FontWeight.bold),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'ملاحظات',
                        cellBuilder: (_, r) => Text(r.notes ?? '-'),
                      ),
                      EnterpriseColumn(
                        label: 'إجراءات',
                        cellBuilder: (_, r) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.edit_outlined, color: colors.edit),
                              onPressed: () => openForm(existing: r),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () => hrRepo.deleteDeductionRequest(r.id),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Manages mandatory check-in times (`production_attendance_rules`).
class AttendanceRulesScreen extends ConsumerStatefulWidget {
  const AttendanceRulesScreen({super.key});

  @override
  ConsumerState<AttendanceRulesScreen> createState() => _AttendanceRulesScreenState();
}

class _AttendanceRulesScreenState extends ConsumerState<AttendanceRulesScreen> {
  final _prodCtrl = TextEditingController();
  final _regCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _prodCtrl.dispose();
    _regCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsStreamProvider).valueOrNull;
    if (s != null && !_loaded) {
      _prodCtrl.text = s.productionRequiredCheckIn ?? '';
      _regCtrl.text = s.regularRequiredCheckIn ?? '';
      _loaded = true;
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'قواعد مواعيد الحضور الإلزامية',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'عند تحديد وقت حضور إلزامي (مثال 08:00:00)، يحسب النظام التأخير والإضافي للعمال مقارنة بالموعد الرسمي (مضاعفة جزاء التأخير للعمال العاديين). اتركه فارغاً للحساب حسب إجمالي الساعات فقط.',
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _prodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'موعد حضور عمال الإنتاج (HH:mm:ss)',
                      hintText: '08:00:00',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _regCtrl,
                    decoration: const InputDecoration(
                      labelText: 'موعد حضور العمال العاديين (HH:mm:ss)',
                      hintText: '08:00:00',
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: s == null
                        ? null
                        : () async {
                            final mods =
                                s.modulesEnabled
                                    ?.split(',')
                                    .where((e) => e.trim().isNotEmpty)
                                    .toList() ??
                                kAllModuleKeys;
                            await ref
                                .read(settingsRepositoryProvider)
                                .updateSettings(
                                  factoryName: s.factoryName,
                                  logo: s.logo,
                                  productionRequiredCheckIn: _prodCtrl.text,
                                  regularRequiredCheckIn: _regCtrl.text,
                                  enabledModules: mods,
                                );
                            if (context.mounted) {
                              showAppToast(context, message: 'تم حفظ قواعد الحضور بنجاح');
                            }
                          },
                    icon: const Icon(Icons.save),
                    label: const Text('حفظ القواعد'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
