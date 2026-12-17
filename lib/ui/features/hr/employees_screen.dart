import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'hr_forms.dart';

/// Complete Employees directory, bulk adjusters, and deleted-employees archive (`employees/`).
class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key, this.standaloneTab});

  final int? standaloneTab;

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  String _search = '';
  String _typeFilter = 'all'; // 'all' | 'regular' | 'production'
  String _genderFilter = 'all'; // 'all' | 'male' | 'female'
  final Set<String> _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, initialIndex: widget.standaloneTab ?? 0, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _showEmployeeForm({EmployeeRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EmployeeFormPage(existing: existing),
      ),
    );
  }

  Future<void> _showBulkAdjustDialog() async {
    if (_selectedIds.isEmpty) return;
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmployeeBulkAdjustPage(employeeIds: _selectedIds.toList()),
      ),
    );
    if (updated == true && mounted) {
      setState(() => _selectedIds.clear());
    }
  }

  @override
  Widget build(BuildContext context) {
    final hrRepo = ref.watch(hrRepositoryProvider);
    final enabledModules = ref.watch(enabledModulesProvider);
    final bool hideRegular = !enabledModules.contains('regular_employees');
    final colors = context.erpColors;

    return Column(
      children: [
        if (widget.standaloneTab == null) ...[
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tabCtrl,
              onTap: (index) => context.go(
                index == 0 ? '/employees' : '/employees/archived',
              ),
              tabs: const [
                Tab(icon: Icon(Icons.groups_rounded), text: 'العمال النشطين'),
                Tab(icon: Icon(Icons.delete_sweep_outlined), text: 'أرشيف المحذوفين'),
              ],
            ),
          ),
          const Divider(height: 1),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => context.go('/employees'),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('رجوع لسجل العاملين'),
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            physics: widget.standaloneTab == null ? null : const NeverScrollableScrollPhysics(),
            children: [
              // Active Employees Tab
              StreamBuilder<List<EmployeeRecord>>(
                stream: hrRepo.watchActiveEmployees(),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return ErrorView(
                      message: 'تعذر تحميل العمال: ${snap.error}',
                      onRetry: () => setState(() {}),
                    );
                  }
                  if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
                    return const LoadingView(message: 'جاري تحميل العمال...');
                  }
                  final list = (snap.data ?? const []).where((e) {
                    if (hideRegular && e.employeeType == 'regular') return false;
                    if (_typeFilter != 'all' && e.employeeType != _typeFilter) return false;
                    if (_genderFilter != 'all' && e.gender != _genderFilter) return false;
                    return ArabicNormalizer.containsNormalized(e.name, _search) ||
                        e.id.toLowerCase().contains(_search.toLowerCase()) ||
                        (e.jobTitle != null &&
                            ArabicNormalizer.containsNormalized(e.jobTitle!, _search));
                  }).toList();

                  return CallbackShortcuts(
                    bindings: <ShortcutActivator, VoidCallback>{
                      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
                          _showEmployeeForm(),
                    },
                    child: SingleChildScrollView(
                      padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppCard(
                            compact: true,
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: 230,
                                  child: TextField(
                                    onChanged: (v) => setState(() => _search = v),
                                    decoration: const InputDecoration(
                                      hintText: 'بحث بالاسم أو الكود E0001...',
                                      prefixIcon: Icon(Icons.search),
                                    ),
                                  ),
                                ),
                                SegmentedButton<String>(
                                  segments: const [
                                    ButtonSegment(value: 'all', label: Text('الكل')),
                                    ButtonSegment(value: 'regular', label: Text('عادي')),
                                    ButtonSegment(value: 'production', label: Text('إنتاج')),
                                  ],
                                  selected: {_typeFilter},
                                  onSelectionChanged: (s) => setState(() => _typeFilter = s.first),
                                ),
                                SegmentedButton<String>(
                                  segments: const [
                                    ButtonSegment(value: 'all', label: Text('الجنسين')),
                                    ButtonSegment(value: 'male', label: Text('ذكور')),
                                    ButtonSegment(value: 'female', label: Text('إناث')),
                                  ],
                                  selected: {_genderFilter},
                                  onSelectionChanged: (s) =>
                                      setState(() => _genderFilter = s.first),
                                ),
                                PrimaryButton(
                                  label: 'إضافة عامل',
                                  icon: Icons.person_add_rounded,
                                  backgroundColor: colors.add,
                                  onPressed: () => _showEmployeeForm(),
                                ),
                                if (_selectedIds.isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: _showBulkAdjustDialog,
                                    icon: const Icon(Icons.tune),
                                    label: Text('تعديل جماعي (${_selectedIds.length})'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final fn =
                                        ref.read(settingsStreamProvider).valueOrNull?.factoryName ??
                                        'مصنع الملابس';
                                    await PdfExportService.showPrintPreviewPage(
                                      context,
                                      report: PrintableReportData(
                                        factoryName: fn,
                                        title: 'قائمة العمال والموظفين',
                                        landscape: true,
                                        headers: const [
                                          'الكود',
                                          'الاسم',
                                          'النوع',
                                          'التصنيف',
                                          'الساعات',
                                          'اليومية',
                                          'الإضافي/س',
                                          'المواصلات',
                                          'الهاتف',
                                        ],
                                        rows: list
                                            .map(
                                              (e) => [
                                                e.id,
                                                e.name,
                                                e.gender == 'female' ? 'أنثى' : 'ذكر',
                                                e.employeeType == 'production' ? 'إنتاج' : 'عادي',
                                                AppFormatters.formatNumber(e.workingHours),
                                                AppFormatters.formatNumber(e.dailySalary),
                                                e.overtimeHourlyRate != null
                                                    ? AppFormatters.formatNumber(
                                                        e.overtimeHourlyRate,
                                                      )
                                                    : '-',
                                                AppFormatters.formatNumber(e.transportAmount),
                                                e.phone ?? '-',
                                              ],
                                            )
                                            .toList(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.print),
                                  label: const Text('طباعة القائمة'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          EnterpriseDataTable<EmployeeRecord>(
                            items: list,
                            emptyIcon: Icons.badge_outlined,
                            emptyMessage: 'لا يوجد عمال مطابقون للبحث',
                            mobileCardBuilder: (ctx, e) => AppCard(
                              compact: true,
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Checkbox(
                                  value: _selectedIds.contains(e.id),
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selectedIds.add(e.id);
                                      } else {
                                        _selectedIds.remove(e.id);
                                      }
                                    });
                                  },
                                ),
                                title: Text(
                                  '${e.id} • ${e.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx).textTheme.titleSmall,
                                ),
                                subtitle: Text(
                                  '${e.employeeType == 'production' ? 'إنتاج' : 'عادي'} • اليومية: ${AppFormatters.formatCurrency(e.dailySalary)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (action) async {
                                    if (action == 'edit') {
                                      await _showEmployeeForm(existing: e);
                                    } else if (action == 'delete') {
                                      final ok = await showConfirmActionDialog(
                                        ctx,
                                        title: 'أرشفة العامل',
                                        message: 'نقل العامل (${e.name}) إلى سجل المحذوفين؟',
                                        isDanger: true,
                                      );
                                      if (ok) {
                                        await hrRepo.softDeleteEmployee(e.id);
                                        if (ctx.mounted) {
                                          showAppToast(
                                            ctx,
                                            message: 'تم نقل (${e.name}) للأرشيف',
                                            actionLabel: 'تراجع',
                                            onAction: () => hrRepo.restoreDeletedEmployee(e.id),
                                          );
                                        }
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'edit', child: Text('تعديل')),
                                    PopupMenuItem(value: 'delete', child: Text('أرشفة')),
                                  ],
                                ),
                              ),
                            ),
                            columns: [
                              EnterpriseColumn(
                                label: 'تحديد',
                                cellBuilder: (_, e) => Checkbox(
                                  value: _selectedIds.contains(e.id),
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selectedIds.add(e.id);
                                      } else {
                                        _selectedIds.remove(e.id);
                                      }
                                    });
                                  },
                                ),
                              ),
                              EnterpriseColumn(
                                label: 'الكود',
                                cellBuilder: (_, e) =>
                                    Text(e.id, style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              EnterpriseColumn(
                                label: 'الاسم والوظيفة',
                                cellBuilder: (_, e) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      e.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    if (e.jobTitle != null && e.jobTitle!.isNotEmpty)
                                      Text(
                                        e.jobTitle!,
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              EnterpriseColumn(
                                label: 'التصنيف',
                                cellBuilder: (ctx, e) => Chip(
                                  label: Text(
                                    '${e.employeeType == 'production' ? 'إنتاج' : 'عادي'} • ${e.salaryType == 'fixed' ? 'ثابت' : 'يومي'}',
                                    style: Theme.of(ctx).textTheme.labelSmall,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              EnterpriseColumn(
                                label: 'اليومية',
                                numeric: true,
                                cellBuilder: (_, e) =>
                                    Text(AppFormatters.formatCurrency(e.dailySalary)),
                              ),
                              EnterpriseColumn(
                                label: 'الساعات',
                                numeric: true,
                                cellBuilder: (_, e) =>
                                    Text(AppFormatters.formatNumber(e.workingHours)),
                              ),
                              EnterpriseColumn(
                                label: 'إضافي/س',
                                numeric: true,
                                cellBuilder: (_, e) => Text(
                                  e.employeeType == 'production' || e.overtimeHourlyRate == null
                                      ? '-'
                                      : AppFormatters.formatNumber(e.overtimeHourlyRate),
                                ),
                              ),
                              EnterpriseColumn(
                                label: 'المواصلات',
                                numeric: true,
                                cellBuilder: (_, e) =>
                                    Text(AppFormatters.formatNumber(e.transportAmount)),
                              ),
                              EnterpriseColumn(
                                label: 'إجراءات',
                                cellBuilder: (ctx, e) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'تعديل',
                                      icon: Icon(Icons.edit_outlined, color: colors.edit),
                                      onPressed: () => _showEmployeeForm(existing: e),
                                    ),
                                    IconButton(
                                      tooltip: 'أرشفة',
                                      icon: Icon(Icons.delete_outline, color: colors.danger),
                                      onPressed: () async {
                                        final ok = await showConfirmActionDialog(
                                          ctx,
                                          title: 'أرشفة العامل',
                                          message: 'نقل العامل (${e.name}) إلى سجل المحذوفين؟',
                                          isDanger: true,
                                        );
                                        if (ok) {
                                          await hrRepo.softDeleteEmployee(e.id);
                                          if (ctx.mounted) {
                                            showAppToast(
                                              ctx,
                                              message: 'تم نقل (${e.name}) للأرشيف',
                                              actionLabel: 'تراجع',
                                              onAction: () => hrRepo.restoreDeletedEmployee(e.id),
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // Deleted Archive Tab
              StreamBuilder<List<DeletedEmployeeRecord>>(
                stream: hrRepo.watchDeletedEmployees(),
                builder: (context, snap) {
                  final archived = snap.data ?? const [];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: EnterpriseDataTable<DeletedEmployeeRecord>(
                      items: archived,
                      emptyMessage: 'لا يوجد عمال في أرشيف المحذوفين',
                      columns: [
                        EnterpriseColumn(label: 'الكود', cellBuilder: (_, e) => Text(e.id)),
                        EnterpriseColumn(label: 'الاسم', cellBuilder: (_, e) => Text(e.name)),
                        EnterpriseColumn(
                          label: 'اليومية',
                          numeric: true,
                          cellBuilder: (_, e) => Text(AppFormatters.formatCurrency(e.dailySalary)),
                        ),
                        EnterpriseColumn(
                          label: 'تاريخ الحذف',
                          cellBuilder: (_, e) => Text(e.deletedAt),
                        ),
                        EnterpriseColumn(
                          label: 'إجراءات',
                          cellBuilder: (ctx, e) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => hrRepo.restoreDeletedEmployee(e.id),
                                icon: const Icon(Icons.restore),
                                label: const Text('استعادة'),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: Icon(Icons.delete_forever, color: colors.danger),
                                onPressed: () async {
                                  final ok = await showConfirmActionDialog(
                                    ctx,
                                    title: 'حذف نهائي',
                                    message: 'سيتم حذف ${e.name} نهائياً. هل أنت متأكد؟',
                                    isDanger: true,
                                  );
                                  if (ok) await hrRepo.permanentlyDeleteArchivedEmployee(e.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
