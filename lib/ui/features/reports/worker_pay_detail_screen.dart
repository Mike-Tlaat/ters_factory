import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/enterprise_data_table.dart';

class WorkerPayDetailScreen extends ConsumerWidget {
  const WorkerPayDetailScreen({
    super.key,
    required this.employeeId,
    required this.startDate,
    required this.endDate,
  });

  final String employeeId;
  final DateTime startDate;
  final DateTime endDate;

  String _statusLabel(String status) => switch (status) {
    'absent' => 'غياب',
    'leave' => 'إجازة',
    _ => 'حضور',
  };

  String _formatTime(String? value) {
    final parsed = DateTime.tryParse(value ?? '');
    return parsed == null ? '-' : AppFormatters.formatTime12hArabic(parsed);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(databaseProvider);
    final repository = ref.watch(hrRepositoryProvider);
    return FutureBuilder<WorkerPayStatement?>(
      future: repository.getRegularWorkerPayStatement(
        employeeId: employeeId,
        start: startDate,
        end: endDate,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('تقرير حساب العامل')),
            body: Center(child: Text('تعذر تحميل التقرير: ${snapshot.error}')),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final statement = snapshot.data;
        if (statement == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('تقرير حساب العامل')),
            body: const Center(child: Text('العامل غير موجود.')),
          );
        }

        final payroll = statement.payroll;
        final summary = payroll.summary;
        final bonuses = payroll.transactions.where((entry) => entry.type == 'bonus').toList();
        final deductions = payroll.transactions
            .where((entry) => entry.type == 'deduction')
            .toList();
        final start = AppFormatters.formatDate(startDate);
        final end = AppFormatters.formatDate(endDate);
        final factoryName =
            ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';

        return Scaffold(
          appBar: AppBar(
            title: Text('تقرير حساب العامل: ${payroll.employee.name}'),
            actions: [
              IconButton(
                tooltip: 'طباعة التقرير',
                icon: const Icon(Icons.print_outlined),
                onPressed: () => PdfExportService.showPrintPreviewPage(
                  context,
                  report: PrintableReportData(
                    factoryName: factoryName,
                    title: 'تقرير حساب العامل: ${payroll.employee.name}',
                    subtitle: 'الفترة من $start إلى $end',
                    summaryCards: [
                      (
                        label: 'إجمالي الراتب الصافي النهائي',
                        value: AppFormatters.formatCurrency(summary.netSalaryWithTransport),
                      ),
                      (label: 'أيام العمل الفعلية', value: '${summary.attendanceDays}'),
                      (
                        label: 'إجمالي الراتب الأساسي',
                        value: AppFormatters.formatCurrency(summary.basicSalary),
                      ),
                      (
                        label: 'ساعات الأوفرتايم',
                        value: AppFormatters.formatNumber(summary.totalOvertimeHours),
                      ),
                      (
                        label: 'خصم التأخير والمرواح',
                        value: AppFormatters.formatCurrency(summary.lateDeduction),
                      ),
                      (
                        label: 'خصم الاستئذان',
                        value: AppFormatters.formatCurrency(summary.deductionRequestDeduction),
                      ),
                      (
                        label: 'إجمالي المكافآت',
                        value: AppFormatters.formatCurrency(summary.bonuses),
                      ),
                      (
                        label: 'إجمالي الخصومات',
                        value: AppFormatters.formatCurrency(summary.manualDeductions),
                      ),
                      (
                        label: 'إجمالي بدل الانتقال',
                        value: AppFormatters.formatCurrency(summary.transportTotal),
                      ),
                    ],
                    headers: const [
                      'التاريخ',
                      'الحالة',
                      'وقت الحضور',
                      'وقت الانصراف',
                      'ساعات الأوفرتايم',
                      'ساعات التأخير',
                      'ساعات الاستئذان',
                      'المواصلات',
                    ],
                    rows: statement.days
                        .map(
                          (day) => [
                            AppFormatters.formatDate(day.date),
                            _statusLabel(day.status),
                            day.checkIn ?? '-',
                            day.checkOut ?? '-',
                            AppFormatters.formatNumber(day.overtimeHours),
                            AppFormatters.formatNumber(day.lateHours),
                            AppFormatters.formatNumber(day.deductionHours),
                            AppFormatters.formatNumber(day.transportAmount),
                          ],
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الفترة من $start إلى $end',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Text(
                          'إجمالي الراتب الصافي النهائي: ${AppFormatters.formatCurrency(summary.netSalaryWithTransport)} جنيه',
                        ),
                        Text('أيام العمل الفعلية: ${summary.attendanceDays} يوم'),
                        Text(
                          'الراتب الأساسي: ${AppFormatters.formatCurrency(summary.basicSalary)} جنيه',
                        ),
                        Text(
                          'ساعات الأوفرتايم: ${AppFormatters.formatNumber(summary.totalOvertimeHours)} ساعة (${AppFormatters.formatCurrency(summary.overtimeSalary)} جنيه)',
                        ),
                        Text(
                          'خصم التأخير والمرواح: ${AppFormatters.formatCurrency(summary.lateDeduction)} جنيه (${AppFormatters.formatNumber(summary.totalLateHours)} ساعة)',
                        ),
                        Text(
                          'خصم الاستئذان: ${AppFormatters.formatCurrency(summary.deductionRequestDeduction)} جنيه (${AppFormatters.formatNumber(summary.totalDeductionRequestHours)} ساعة)',
                        ),
                        Text(
                          'إجمالي المكافآت: ${AppFormatters.formatCurrency(summary.bonuses)} جنيه',
                        ),
                        Text(
                          'إجمالي الخصومات: ${AppFormatters.formatCurrency(summary.manualDeductions)} جنيه',
                        ),
                        Text(
                          'إجمالي بدل الانتقال: ${AppFormatters.formatCurrency(summary.transportTotal)} جنيه',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<WorkerDailyReportRow>(
                  items: statement.days,
                  emptyMessage: 'لا توجد سجلات حضور للفترة',
                  columns: [
                    EnterpriseColumn(
                      label: 'التاريخ',
                      cellBuilder: (_, day) => Text(AppFormatters.formatDate(day.date)),
                    ),
                    EnterpriseColumn(
                      label: 'الحالة',
                      cellBuilder: (_, day) => Text(
                        _statusLabel(day.status),
                        style: TextStyle(
                          color: day.status == 'present'
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'وقت الحضور',
                      cellBuilder: (_, day) => Text(_formatTime(day.checkIn)),
                    ),
                    EnterpriseColumn(
                      label: 'وقت الانصراف',
                      cellBuilder: (_, day) => Text(_formatTime(day.checkOut)),
                    ),
                    EnterpriseColumn(
                      label: 'ساعات الأوفرتايم',
                      numeric: true,
                      cellBuilder: (_, day) => Text(AppFormatters.formatNumber(day.overtimeHours)),
                    ),
                    EnterpriseColumn(
                      label: 'ساعات التأخير',
                      numeric: true,
                      cellBuilder: (_, day) => Text(AppFormatters.formatNumber(day.lateHours)),
                    ),
                    EnterpriseColumn(
                      label: 'ساعات الاستئذان',
                      numeric: true,
                      cellBuilder: (_, day) => Text(AppFormatters.formatNumber(day.deductionHours)),
                    ),
                    EnterpriseColumn(
                      label: 'المواصلات',
                      numeric: true,
                      cellBuilder: (_, day) =>
                          Text(AppFormatters.formatNumber(day.transportAmount)),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _WorkerTransactionsTable(title: 'سجل المكافآت (البونص)', rows: bonuses),
                const SizedBox(height: AppSpacing.md),
                _WorkerTransactionsTable(title: 'سجل الخصومات', rows: deductions),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WorkerTransactionsTable extends StatelessWidget {
  const _WorkerTransactionsTable({required this.title, required this.rows});

  final String title;
  final List<SalaryTransactionRecord> rows;

  @override
  Widget build(BuildContext context) {
    final isBonus = title.contains('المكافآت');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<SalaryTransactionRecord>(
          items: rows,
          emptyMessage: isBonus ? 'لا توجد مكافآت مسجلة' : 'لا توجد خصومات مسجلة',
          columns: [
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'المبلغ',
              cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.amount)),
            ),
            EnterpriseColumn(label: 'الملاحظات', cellBuilder: (_, row) => Text(row.notes ?? '-')),
          ],
        ),
      ],
    );
  }
}
