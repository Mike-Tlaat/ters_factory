import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/attendance_calculator.dart';
import '../../../domain/logic/formatters.dart';
import '../../../domain/logic/payroll_calculator.dart';
import '../../core/widgets/enterprise_data_table.dart';

class FixedSalaryReportsIndexScreen extends ConsumerStatefulWidget {
  const FixedSalaryReportsIndexScreen({super.key});

  @override
  ConsumerState<FixedSalaryReportsIndexScreen> createState() =>
      _FixedSalaryReportsIndexScreenState();
}

class _FixedSalaryReportsIndexScreenState extends ConsumerState<FixedSalaryReportsIndexScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _payoutType = 'month';
  int _cycleNo = 1;
  String? _employeeId;

  String get _monthKey => AppFormatters.formatMonthKey(_month);
  int get _cycleCount => AttendanceCalculator.cyclesPerMonth(_payoutType);

  String _payoutLabel(String value) => switch (value) {
    'week' => 'بالأسبوع',
    'custom' => 'بالمدة',
    _ => 'بالشهر',
  };

  Future<void> _pickMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDatePickerMode: DatePickerMode.year,
      locale: const Locale('ar'),
    );
    if (selected == null) return;
    setState(() => _month = DateTime(selected.year, selected.month));
  }

  void _showReport(String employeeId) {
    final location = Uri(
      path: '/reports/fixed/view',
      queryParameters: {
        'employee_id': employeeId,
        'payout_type': _payoutType,
        'salary_month': _monthKey,
        'cycle_no': '$_cycleNo',
      },
    );
    context.go(location.toString());
  }

  Future<void> _printAll(List<FixedSalaryWorkerStatement> statements) async {
    final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    final visible = statements.where((statement) => statement.enrollment.payoutType == _payoutType);
    final rows = <List<String>>[];
    for (final statement in visible) {
      for (final cycle in statement.cycles) {
        rows.add([
          statement.employee.id,
          statement.employee.name,
          '${cycle.cycleNo}',
          AppFormatters.formatNumber(cycle.baseSalaryPerCycle),
          AppFormatters.formatNumber(cycle.bonuses),
          AppFormatters.formatNumber(cycle.deductions),
          AppFormatters.formatNumber(cycle.netSalary),
        ]);
      }
    }
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: factoryName,
        title: 'تقرير الرواتب الثابتة (وقت القبض)',
        subtitle: 'شهر $_monthKey | فئة القبض ${_payoutLabel(_payoutType)}',
        headers: const ['كود الموظف', 'اسم الموظف', 'المرة', 'أساسي', 'مكافآت', 'خصومات', 'الصافي'],
        rows: rows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(hrRepositoryProvider);
    final future = repository.computeFixedPayroll(monthKey: _monthKey);

    return FutureBuilder<List<FixedSalaryWorkerStatement>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('تقرير الرواتب الثابتة')),
            body: Center(child: Text('تعذر تحميل الموظفين: ${snapshot.error}')),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final allStatements = snapshot.data!;
        final employees = allStatements
            .where((statement) => statement.enrollment.payoutType == _payoutType)
            .toList();
        final selectedEmployeeId = employees.any((row) => row.employee.id == _employeeId)
            ? _employeeId
            : (employees.isEmpty ? null : employees.first.employee.id);

        return Scaffold(
          appBar: AppBar(title: const Text('تقرير الرواتب الثابتة (وقت القبض)')),
          body: SingleChildScrollView(
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        onPressed: () => _printAll(allStatements),
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('طباعة الكل للرواتب الثابتة'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: _payoutType,
                              decoration: const InputDecoration(labelText: 'فئة القبض'),
                              items: const [
                                DropdownMenuItem(value: 'month', child: Text('بالشهر')),
                                DropdownMenuItem(value: 'week', child: Text('بالأسبوع')),
                                DropdownMenuItem(value: 'custom', child: Text('بالمدة')),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _payoutType = value;
                                  _cycleNo = 1;
                                  _employeeId = null;
                                });
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton.icon(
                              onPressed: _pickMonth,
                              icon: const Icon(Icons.calendar_month),
                              label: Text('الشهر: $_monthKey'),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<int>(
                              initialValue: _cycleNo.clamp(1, _cycleCount),
                              decoration: const InputDecoration(labelText: 'المرة'),
                              items: List.generate(
                                _cycleCount,
                                (index) => DropdownMenuItem(
                                  value: index + 1,
                                  child: Text('المرة ${index + 1}'),
                                ),
                              ),
                              onChanged: (value) => setState(() => _cycleNo = value ?? 1),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<String>(
                              initialValue: selectedEmployeeId,
                              decoration: const InputDecoration(labelText: 'اسم الموظف'),
                              items: employees
                                  .map(
                                    (statement) => DropdownMenuItem(
                                      value: statement.employee.id,
                                      child: Text(
                                        '${statement.employee.name} - ${statement.employee.gender == 'female' ? 'أنثى' : 'ذكر'} - ${_payoutLabel(statement.enrollment.payoutType)}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) => setState(() => _employeeId = value),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              onPressed: selectedEmployeeId == null
                                  ? null
                                  : () => _showReport(selectedEmployeeId),
                              icon: const Icon(Icons.visibility_outlined),
                              label: const Text('عرض التقرير في صفحة منفصلة'),
                            ),
                            if (employees.isEmpty) ...[
                              const SizedBox(height: AppSpacing.sm),
                              const Text('لا يوجد موظفون مسجلون في فئة القبض المختارة.'),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class FixedSalaryReportScreen extends ConsumerWidget {
  const FixedSalaryReportScreen({
    super.key,
    required this.employeeId,
    required this.payoutType,
    required this.monthKey,
    required this.cycleNo,
  });

  final String employeeId;
  final String payoutType;
  final String monthKey;
  final int cycleNo;

  String _payoutLabel(String value) => switch (value) {
    'week' => 'بالأسبوع',
    'custom' => 'بالمدة',
    _ => 'بالشهر',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(hrRepositoryProvider);
    return FutureBuilder<List<FixedSalaryWorkerStatement>>(
      future: repository.computeFixedPayroll(monthKey: monthKey, employeeId: employeeId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('تقرير الراتب الثابت')),
            body: Center(child: Text('تعذر تحميل التقرير: ${snapshot.error}')),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final statement = snapshot.data
            ?.where((item) => item.enrollment.payoutType == payoutType)
            .firstOrNull;
        if (statement == null || cycleNo < 1 || cycleNo > statement.cycles.length) {
          return Scaffold(
            appBar: AppBar(title: const Text('تقرير الراتب الثابت')),
            body: const Center(child: Text('الموظف لا يتبع فئة القبض المختارة.')),
          );
        }

        final cycle = statement.cycles[cycleNo - 1];
        final bonuses = statement.transactions
            .where((tx) => tx.cycleNo == cycleNo && tx.type == 'bonus')
            .toList();
        final deductions = statement.transactions
            .where((tx) => tx.cycleNo == cycleNo && tx.type == 'deduction')
            .toList();
        final payments = ref.watch(hrRepositoryProvider).watchSalaryPayments();
        final factoryName =
            ref.watch(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';

        return StreamBuilder<List<SalaryPaymentRecord>>(
          stream: payments,
          builder: (context, paymentSnapshot) {
            final isPaid = (paymentSnapshot.data ?? const []).any(
              (payment) =>
                  payment.employeeId == employeeId &&
                  payment.payrollMode == 'fixed' &&
                  payment.payoutMethod == payoutType &&
                  payment.paymentMonth == monthKey &&
                  payment.fixedCycleNo == cycleNo,
            );

            return Scaffold(
              appBar: AppBar(
                title: Text('تقرير الراتب الثابت: ${statement.employee.name}'),
                actions: [
                  IconButton(
                    tooltip: 'طباعة التقرير',
                    icon: const Icon(Icons.print_outlined),
                    onPressed: () => PdfExportService.showPrintPreviewPage(
                      context,
                      report: PrintableReportData(
                        factoryName: factoryName,
                        title: 'تقرير الراتب الثابت: ${statement.employee.name}',
                        subtitle:
                            'شهر $monthKey - المرة $cycleNo (فئة: ${_payoutLabel(payoutType)})',
                        summaryCards: [
                          (
                            label: 'صافي المرة',
                            value: AppFormatters.formatCurrency(cycle.netSalary),
                          ),
                        ],
                        headers: const ['المرة', 'أساسي', 'مكافآت', 'خصومات', 'الصافي'],
                        rows: statement.cycles
                            .map(
                              (item) => [
                                '${item.cycleNo}',
                                AppFormatters.formatNumber(item.baseSalaryPerCycle),
                                AppFormatters.formatNumber(item.bonuses),
                                AppFormatters.formatNumber(item.deductions),
                                AppFormatters.formatNumber(item.netSalary),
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
                      'شهر $monthKey - المرة $cycleNo (فئة: ${_payoutLabel(payoutType)})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      isPaid
                          ? 'تنبيه: هذه المرة تم قبضها بالفعل في هذا الشهر.'
                          : 'هذه المرة لم تُقبض بعد.',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    EnterpriseDataTable<FixedCyclePayrollSummary>(
                      items: [cycle],
                      columns: [
                        EnterpriseColumn(
                          label: 'الثابت الشهري',
                          cellBuilder: (_, __) => Text(
                            AppFormatters.formatCurrency(statement.enrollment.fixedSalaryAmount),
                          ),
                        ),
                        EnterpriseColumn(
                          label: 'مرات القبض/شهر',
                          cellBuilder: (_, __) => Text('${statement.cycles.length}'),
                        ),
                        EnterpriseColumn(
                          label: 'أساسي المرة',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.baseSalaryPerCycle)),
                        ),
                        EnterpriseColumn(
                          label: 'مكافآت المرة',
                          cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.bonuses)),
                        ),
                        EnterpriseColumn(
                          label: 'خصومات المرة',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.deductions)),
                        ),
                        EnterpriseColumn(
                          label: 'صافي المرة',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.netSalary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'التقسيم التلقائي لكل مرات الشهر',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    EnterpriseDataTable<FixedCyclePayrollSummary>(
                      items: statement.cycles,
                      columns: [
                        EnterpriseColumn(
                          label: 'المرة',
                          cellBuilder: (_, row) => Text(
                            'المرة ${row.cycleNo}${row.cycleNo == cycleNo ? ' (الحالية)' : ''}',
                          ),
                        ),
                        EnterpriseColumn(
                          label: 'أساسي',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.baseSalaryPerCycle)),
                        ),
                        EnterpriseColumn(
                          label: 'مكافآت',
                          cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.bonuses)),
                        ),
                        EnterpriseColumn(
                          label: 'خصومات',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.deductions)),
                        ),
                        EnterpriseColumn(
                          label: 'الصافي',
                          cellBuilder: (_, row) =>
                              Text(AppFormatters.formatCurrency(row.netSalary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _TransactionsTable(title: 'سجل المكافآت (المرة المختارة)', rows: bonuses),
                    const SizedBox(height: AppSpacing.md),
                    _TransactionsTable(title: 'سجل الخصومات (المرة المختارة)', rows: deductions),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _TransactionsTable extends StatelessWidget {
  const _TransactionsTable({required this.title, required this.rows});

  final String title;
  final List<FixedSalaryTransactionRecord> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        EnterpriseDataTable<FixedSalaryTransactionRecord>(
          items: rows,
          emptyMessage: title.startsWith('سجل المكافآت')
              ? 'لا توجد مكافآت مسجلة'
              : 'لا توجد خصومات مسجلة',
          columns: [
            EnterpriseColumn(label: 'المرة', cellBuilder: (_, row) => Text('${row.cycleNo}')),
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
