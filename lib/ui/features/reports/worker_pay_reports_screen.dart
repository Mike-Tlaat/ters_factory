import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';

/// Worker Pay Reports including Transport Allowance (`reports/reports_view` & `reports_print_all`).
class WorkerPayReportsScreen extends ConsumerStatefulWidget {
  const WorkerPayReportsScreen({super.key});

  @override
  ConsumerState<WorkerPayReportsScreen> createState() => _WorkerPayReportsScreenState();
}

class _WorkerPayReportsScreenState extends ConsumerState<WorkerPayReportsScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final b = AppFormatters.monthBounds(DateTime.now());
    _start = b.start;
    _end = b.end;
  }

  Future<void> _printAllWorkerSlips(List<RegularPayrollRow> rows) async {
    final fn = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    final total = rows.fold<double>(0, (a, r) => a + r.summary.netSalaryWithTransport);
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: fn,
        title: 'كشف صرف تقارير العمال (شامل بدل المواصلات)',
        subtitle: 'من ${AppFormatters.formatDate(_start)} إلى ${AppFormatters.formatDate(_end)}',
        landscape: true,
        summaryCards: [
          (label: 'عدد العمال', value: '${rows.length}'),
          (label: 'الإجمالي العام بالبدلات', value: AppFormatters.formatCurrency(total)),
        ],
        headers: const [
          'الكود',
          'الاسم',
          'الأيام',
          'الأساسي',
          'الإضافي',
          'المواصلات',
          'المكافآت',
          'الخصومات',
          'تأخير',
          'استئذان',
          'الصافي المستحق',
        ],
        rows: rows
            .map(
              (r) => [
                r.employee.id,
                r.employee.name,
                '${r.summary.attendanceDays}',
                AppFormatters.formatNumber(r.summary.basicSalary),
                AppFormatters.formatNumber(r.summary.overtimeSalary),
                AppFormatters.formatNumber(r.summary.transportTotal),
                AppFormatters.formatNumber(r.summary.bonuses),
                AppFormatters.formatNumber(r.summary.manualDeductions),
                AppFormatters.formatNumber(r.summary.lateDeduction),
                AppFormatters.formatNumber(r.summary.deductionRequestDeduction),
                AppFormatters.formatNumber(r.summary.netSalaryWithTransport),
              ],
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final hrRepo = ref.watch(hrRepositoryProvider);
    final colors = context.erpColors;

    return FutureBuilder<List<RegularPayrollRow>>(
      future: hrRepo.computeRegularPayroll(start: _start, end: _end),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل تقارير الرواتب',
            onRetry: () => setState(() {}),
          );
        }
        if (!snap.hasData) return const LoadingView();
        final rows = snap.data!;
        final totalTransport = rows.fold<double>(0, (acc, r) => acc + r.summary.transportTotal);
        final totalWithTransport = rows.fold<double>(
          0,
          (acc, r) => acc + r.summary.netSalaryWithTransport,
        );

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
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
                      onPressed: () => context.go('/reports/fixed'),
                      icon: const Icon(Icons.wallet_outlined),
                      label: const Text('تقارير الرواتب الثابتة'),
                    ),
                    PrimaryButton(
                      label: 'طباعة كشف الكل (PDF)',
                      icon: Icons.print_rounded,
                      onPressed: () => _printAllWorkerSlips(rows),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, kpiConstraints) {
                    final w = kpiConstraints.maxWidth;
                    final cols = w >= 540 ? 2 : 1;
                    final cardW = (w - (12 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: cardW,
                          child: KpiCard(
                            title: 'إجمالي بدلات المواصلات',
                            value: AppFormatters.formatCurrency(totalTransport),
                            icon: Icons.directions_bus_outlined,
                            accentColor: colors.info,
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: KpiCard(
                            title: 'صافي المستحق شامل المواصلات',
                            value: AppFormatters.formatCurrency(totalWithTransport),
                            icon: Icons.payments_rounded,
                            accentColor: colors.save,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                EnterpriseDataTable<RegularPayrollRow>(
                  items: rows,
                  onRowTap: (row) => context.go(
                    Uri(
                      path: '/reports/worker/${Uri.encodeComponent(row.employee.id)}',
                      queryParameters: {
                        'start_date': AppFormatters.formatDate(_start),
                        'end_date': AppFormatters.formatDate(_end),
                      },
                    ).toString(),
                  ),
                  columns: [
                    EnterpriseColumn(label: 'الكود', cellBuilder: (_, r) => Text(r.employee.id)),
                    EnterpriseColumn(
                      label: 'الاسم',
                      cellBuilder: (_, r) => Text(
                        r.employee.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'الحضور (مدفوعة)',
                      numeric: true,
                      cellBuilder: (_, r) =>
                          Text('${r.summary.attendanceDays} (${r.summary.paidLeaveDays})'),
                    ),
                    EnterpriseColumn(
                      label: 'الأساسي + الإضافي',
                      numeric: true,
                      cellBuilder: (_, r) => Text(
                        AppFormatters.formatNumber(
                          r.summary.basicSalary + r.summary.overtimeSalary,
                        ),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'بدل المواصلات',
                      numeric: true,
                      cellBuilder: (_, r) => Text(
                        AppFormatters.formatCurrency(r.summary.transportTotal),
                        style: TextStyle(color: colors.info, fontWeight: FontWeight.w600),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'خصومات وتأخير',
                      numeric: true,
                      cellBuilder: (_, r) => Text(
                        '-${AppFormatters.formatNumber(r.summary.manualDeductions + r.summary.lateDeduction + r.summary.deductionRequestDeduction)}',
                        style: TextStyle(color: colors.danger),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'صافي الصرف النهائي',
                      numeric: true,
                      cellBuilder: (_, r) => Text(
                        AppFormatters.formatCurrency(r.summary.netSalaryWithTransport),
                        style: TextStyle(color: colors.save, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
