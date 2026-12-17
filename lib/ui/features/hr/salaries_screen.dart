import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'hr_forms.dart';

/// Complete Payroll Hub: Regular Payroll, Fixed Salary Cycles, Bonuses/Deductions & Payout Log.
class SalariesScreen extends ConsumerStatefulWidget {
  const SalariesScreen({super.key, this.standaloneTab});

  final int? standaloneTab;

  @override
  ConsumerState<SalariesScreen> createState() => _SalariesScreenState();
}

class _SalariesScreenState extends ConsumerState<SalariesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  late DateTime _start;
  late DateTime _end;
  late String _fixedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final b = AppFormatters.monthBounds(now);
    _start = b.start;
    _end = b.end;
    _fixedMonth = AppFormatters.formatMonthKey(now);
    _tabCtrl = TabController(length: 3, initialIndex: widget.standaloneTab ?? 0, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddBonusOrDeduction({
    required String employeeId,
    required String employeeName,
    required bool isFixed,
    int defaultCycle = 1,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SalaryTransactionFormPage(
          employeeId: employeeId,
          employeeName: employeeName,
          isFixed: isFixed,
          defaultCycle: defaultCycle,
        ),
      ),
    );
    if (saved == true && mounted) setState(() {});
  }

  Future<void> _showEnrollFixedDialog() async {
    final hrRepo = ref.read(hrRepositoryProvider);
    final emps = await hrRepo.getActiveEmployees();
    if (emps.isEmpty || !mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FixedSalaryEnrollFormPage(employees: emps),
      ),
    );
    if (saved == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final hrRepo = ref.watch(hrRepositoryProvider);
    final colors = context.erpColors;

    return Column(
      children: [
        if (widget.standaloneTab == null) ...[
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tabCtrl,
              onTap: (index) => context.go(
                switch (index) {
                  0 => '/salaries/regular',
                  1 => '/salaries/fixed',
                  _ => '/salaries/payments',
                },
              ),
              tabs: const [
                Tab(icon: Icon(Icons.schedule), text: 'الرواتب المنتظمة'),
                Tab(icon: Icon(Icons.calendar_month), text: 'المرتبات الثابتة'),
                Tab(icon: Icon(Icons.history), text: 'سجل الصرف المدفوع'),
              ],
            ),
          ),
          const Divider(height: 1),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => context.go('/salaries'),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('رجوع لكشوفات الرواتب'),
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            physics: widget.standaloneTab == null ? null : const NeverScrollableScrollPhysics(),
            children: [
              // Regular Payroll Tab
              FutureBuilder<List<RegularPayrollRow>>(
                future: hrRepo.computeRegularPayroll(start: _start, end: _end),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text('تعذر حساب الرواتب: ${snap.error}'));
                  }
                  final rows = snap.data ?? const [];
                  final grandNet = rows.fold<double>(
                    0,
                    (acc, r) => acc + r.summary.netSalaryWithoutTransport,
                  );

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DateRangeBar(
                          startDate: _start,
                          endDate: _end,
                          onRangeChanged: (s, e) => setState(() {
                            _start = s;
                            _end = e;
                          }),
                          extraActions: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                final fn =
                                    ref.read(settingsStreamProvider).valueOrNull?.factoryName ??
                                    'مصنع الملابس';
                                await PdfExportService.showPrintPreviewPage(
                                  context,
                                  report: PrintableReportData(
                                    factoryName: fn,
                                    title: 'كشف الرواتب المنتظمة',
                                    subtitle:
                                        'من ${AppFormatters.formatDate(_start)} إلى ${AppFormatters.formatDate(_end)}',
                                    landscape: true,
                                    summaryCards: [
                                      (
                                        label: 'إجمالي صافي الرواتب',
                                        value: AppFormatters.formatCurrency(grandNet),
                                      ),
                                    ],
                                    headers: const [
                                      'الكود',
                                      'الاسم',
                                      'الأيام',
                                      'الأساسي',
                                      'الإضافي',
                                      'المكافآت',
                                      'الخصومات',
                                      'خصم تأخير',
                                      'استئذان',
                                      'الصافي',
                                    ],
                                    rows: rows
                                        .map(
                                          (r) => [
                                            r.employee.id,
                                            r.employee.name,
                                            '${r.summary.attendanceDays}',
                                            AppFormatters.formatNumber(r.summary.basicSalary),
                                            AppFormatters.formatNumber(r.summary.overtimeSalary),
                                            AppFormatters.formatNumber(r.summary.bonuses),
                                            AppFormatters.formatNumber(r.summary.manualDeductions),
                                            AppFormatters.formatNumber(r.summary.lateDeduction),
                                            AppFormatters.formatNumber(
                                              r.summary.deductionRequestDeduction,
                                            ),
                                            AppFormatters.formatNumber(
                                              r.summary.netSalaryWithoutTransport,
                                            ),
                                          ],
                                        )
                                        .toList(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.print),
                              label: const Text('طباعة الكشف PDF'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 260,
                              child: KpiCard(
                                title: 'إجمالي صافي مستحق',
                                value: AppFormatters.formatCurrency(grandNet),
                                icon: Icons.payments_rounded,
                                accentColor: colors.save,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        EnterpriseDataTable<RegularPayrollRow>(
                          items: rows,
                          columns: [
                            EnterpriseColumn(
                              label: 'الكود',
                              cellBuilder: (_, r) => Text(r.employee.id),
                            ),
                            EnterpriseColumn(
                              label: 'الاسم',
                              cellBuilder: (_, r) => Text(
                                r.employee.name,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'أيام الحضور',
                              numeric: true,
                              cellBuilder: (_, r) => Text('${r.summary.attendanceDays} يوم'),
                            ),
                            EnterpriseColumn(
                              label: 'الأساسي',
                              numeric: true,
                              cellBuilder: (_, r) =>
                                  Text(AppFormatters.formatNumber(r.summary.basicSalary)),
                            ),
                            EnterpriseColumn(
                              label: 'الإضافي',
                              numeric: true,
                              cellBuilder: (_, r) =>
                                  Text(AppFormatters.formatNumber(r.summary.overtimeSalary)),
                            ),
                            EnterpriseColumn(
                              label: 'مكافآت / خصم',
                              numeric: true,
                              cellBuilder: (_, r) => Text(
                                '+${AppFormatters.formatNumber(r.summary.bonuses)} / -${AppFormatters.formatNumber(r.summary.manualDeductions)}',
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'تأخير + استئذان',
                              numeric: true,
                              cellBuilder: (_, r) => Text(
                                '-${AppFormatters.formatNumber(r.summary.lateDeduction + r.summary.deductionRequestDeduction)}',
                                style: TextStyle(color: colors.danger),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'الصافي',
                              numeric: true,
                              cellBuilder: (_, r) => Text(
                                AppFormatters.formatCurrency(r.summary.netSalaryWithoutTransport),
                                style: TextStyle(color: colors.save, fontWeight: FontWeight.w800),
                              ),
                            ),
                            EnterpriseColumn(
                              label: 'إجراءات',
                              cellBuilder: (ctx, r) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'إضافة مكافأة أو خصم',
                                    icon: Icon(Icons.add_circle_outline, color: colors.add),
                                    onPressed: () => _showAddBonusOrDeduction(
                                      employeeId: r.employee.id,
                                      employeeName: r.employee.name,
                                      isFixed: false,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'توثيق صرف الراتب',
                                    icon: Icon(Icons.check_circle_outline, color: colors.save),
                                    onPressed: () async {
                                      await hrRepo.recordSalaryPayment(
                                        employeeId: r.employee.id,
                                        payrollMode: 'regular',
                                        payoutMethod: 'range',
                                        startDate: AppFormatters.formatDate(_start),
                                        endDate: AppFormatters.formatDate(_end),
                                        basicSalary: r.summary.basicSalary,
                                        overtimeSalary: r.summary.overtimeSalary,
                                        bonuses: r.summary.bonuses,
                                        deductions: r.summary.manualDeductions,
                                        lateDeduction: r.summary.lateDeduction,
                                        deductionRequestDeduction:
                                            r.summary.deductionRequestDeduction,
                                        netSalary: r.summary.netSalaryWithoutTransport,
                                      );
                                      if (ctx.mounted) {
                                        showAppToast(
                                          ctx,
                                          message: 'تم توثيق صرف راتب ${r.employee.name}',
                                        );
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
                  );
                },
              ),

              // Fixed Salaries Tab
              FutureBuilder<List<FixedSalaryWorkerStatement>>(
                future: hrRepo.computeFixedPayroll(monthKey: _fixedMonth),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text('تعذر تحميل المرتبات الثابتة: ${snap.error}'));
                  }
                  final list = snap.data ?? const [];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'الشهر: $_fixedMonth',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                FilledButton.icon(
                                  onPressed: _showEnrollFixedDialog,
                                  icon: const Icon(Icons.person_add_alt_1),
                                  label: const Text('إضافة موظف راتب ثابت'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ...list.map(
                          (st) => Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    alignment: WrapAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${st.employee.id} - ${st.employee.name} (راتب: ${AppFormatters.formatCurrency(st.enrollment.fixedSalaryAmount)} • نظام: ${st.enrollment.payoutType})',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          FilledButton.tonalIcon(
                                            onPressed: () => _showAddBonusOrDeduction(
                                              employeeId: st.employee.id,
                                              employeeName: st.employee.name,
                                              isFixed: true,
                                            ),
                                            icon: const Icon(Icons.add),
                                            label: const Text('مكافأة / خصم'),
                                          ),
                                          IconButton(
                                            tooltip: 'إلغاء من النظام الثابت',
                                            icon: Icon(
                                              Icons.remove_circle_outline,
                                              color: colors.danger,
                                            ),
                                            onPressed: () async {
                                              await hrRepo.removeFromFixedSalary(st.employee.id);
                                              if (mounted) setState(() {});
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: st.cycles
                                        .map(
                                          (c) => Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              borderRadius: AppRadius.card,
                                              border: Border.all(color: colors.border),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'دورة #${c.cycleNo}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                Text(
                                                  'الأساسي: ${AppFormatters.formatNumber(c.baseSalaryPerCycle)}',
                                                ),
                                                Text(
                                                  'مكافآت: ${AppFormatters.formatNumber(c.bonuses)} | خصم: ${AppFormatters.formatNumber(c.deductions)}',
                                                ),
                                                Text(
                                                  'الصافي: ${AppFormatters.formatCurrency(c.netSalary)}',
                                                  style: TextStyle(
                                                    color: colors.save,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Payout History Tab
              StreamBuilder<List<SalaryPaymentRecord>>(
                stream: hrRepo.watchSalaryPayments(),
                builder: (context, snap) {
                  final list = snap.data ?? const [];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: EnterpriseDataTable<SalaryPaymentRecord>(
                      items: list,
                      emptyMessage: 'لم يتم توثيق دفعات رواتب بعد',
                      columns: [
                        EnterpriseColumn(
                          label: 'كود العامل',
                          cellBuilder: (_, p) => Text(p.employeeId),
                        ),
                        EnterpriseColumn(
                          label: 'النظام',
                          cellBuilder: (_, p) => Text(p.payrollMode),
                        ),
                        EnterpriseColumn(
                          label: 'الفترة',
                          cellBuilder: (_, p) => Text('${p.startDate} ← ${p.endDate}'),
                        ),
                        EnterpriseColumn(
                          label: 'الصافي المدفوع',
                          numeric: true,
                          cellBuilder: (_, p) => Text(
                            AppFormatters.formatCurrency(p.netSalary),
                            style: TextStyle(color: colors.save, fontWeight: FontWeight.bold),
                          ),
                        ),
                        EnterpriseColumn(
                          label: 'تاريخ التوثيق',
                          cellBuilder: (_, p) => Text(p.paidAt),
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
