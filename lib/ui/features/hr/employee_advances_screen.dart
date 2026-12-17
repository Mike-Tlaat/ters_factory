import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../data/providers/app_providers.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'hr_forms.dart';

/// Employee Advances ledger (`employee_advances` + auto treasury/salary deduction sync).
class EmployeeAdvancesScreen extends ConsumerStatefulWidget {
  const EmployeeAdvancesScreen({super.key});

  @override
  ConsumerState<EmployeeAdvancesScreen> createState() => _EmployeeAdvancesScreenState();
}

class _EmployeeAdvancesScreenState extends ConsumerState<EmployeeAdvancesScreen> {
  String _search = '';
  String _genderFilter = 'all';

  Future<void> _showAdvanceForm(
    List<EmployeeRecord> employees, {
    EmployeeAdvanceRecord? existing,
  }) async {
    if (employees.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EmployeeAdvanceFormPage(
          employees: employees,
          existing: existing,
        ),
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
            message: 'تعذر تحميل العمال: ${empSnap.error}',
            onRetry: () => setState(() {}),
          );
        }
        final emps = empSnap.data ?? const [];
        final empMap = {for (final e in emps) e.id: e};

        return StreamBuilder<List<EmployeeAdvanceRecord>>(
          stream: hrRepo.watchEmployeeAdvances(),
          builder: (context, advSnap) {
            if (advSnap.hasError) {
              return ErrorView(
                message: 'تعذر تحميل سلف العمال: ${advSnap.error}',
                onRetry: () => setState(() {}),
              );
            }
            if ((empSnap.connectionState == ConnectionState.waiting && !empSnap.hasData) ||
                (advSnap.connectionState == ConnectionState.waiting && !advSnap.hasData)) {
              return const LoadingView(message: 'جاري تحميل سلف العمال...');
            }
            final allAdv = advSnap.data ?? const [];

            final Map<String, double> balances = {};
            for (final a in allAdv) {
              if (a.employeeId == null) continue;
              final delta = a.type == 'take' ? a.amount : -a.amount;
              balances[a.employeeId!] = (balances[a.employeeId!] ?? 0) + delta;
            }
            double totalReceivable = 0;
            double totalPayable = 0;
            for (final b in balances.values) {
              if (b > 0) totalReceivable += b;
              if (b < 0) totalPayable += b.abs();
            }

            final filtered = allAdv.where((a) {
              final emp = empMap[a.employeeId];
              if (_genderFilter != 'all' && emp?.gender != _genderFilter) return false;
              return ArabicNormalizer.containsNormalized(emp?.name ?? '', _search) ||
                  (a.employeeId ?? '').toLowerCase().contains(_search.toLowerCase()) ||
                  ArabicNormalizer.containsNormalized(a.notes ?? '', _search);
            }).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                              title: 'سلف مستحقة لنا على العمال',
                              value: AppFormatters.formatCurrency(totalReceivable),
                              icon: Icons.account_balance_wallet_outlined,
                              accentColor: colors.save,
                            ),
                          ),
                          SizedBox(
                            width: cardW,
                            child: KpiCard(
                              title: 'رصيد مستحق علينا للعمال',
                              value: AppFormatters.formatCurrency(totalPayable),
                              icon: Icons.payments_outlined,
                              accentColor: colors.danger,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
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
                                hintText: 'بحث بالعامل أو الملاحظات...',
                                prefixIcon: Icon(Icons.search),
                              ),
                            ),
                          ),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'all', label: Text('الكل')),
                              ButtonSegment(value: 'male', label: Text('ذكور')),
                              ButtonSegment(value: 'female', label: Text('إناث')),
                            ],
                            selected: {_genderFilter},
                            onSelectionChanged: (s) => setState(() => _genderFilter = s.first),
                          ),
                          PrimaryButton(
                            label: 'إضافة سلفة / سداد',
                            icon: Icons.add,
                            backgroundColor: colors.add,
                            onPressed: () => _showAdvanceForm(emps),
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
                                  title: 'سجل سلف العمال',
                                  headers: const [
                                    'العامل',
                                    'النوع',
                                    'الطريقة',
                                    'المبلغ',
                                    'التاريخ',
                                    'ملاحظات',
                                  ],
                                  rows: filtered
                                      .map(
                                        (a) => [
                                          '${a.employeeId ?? "-"} - ${empMap[a.employeeId]?.name ?? "-"}',
                                          a.type == 'take' ? 'سلفة' : 'سداد',
                                          a.type == 'take'
                                              ? 'خزينة'
                                              : (a.repayMethod == 'salary' ? 'من الراتب' : 'نقدي'),
                                          AppFormatters.formatNumber(a.amount),
                                          a.date,
                                          a.notes ?? '-',
                                        ],
                                      )
                                      .toList(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.print),
                            label: const Text('طباعة PDF'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  EnterpriseDataTable<EmployeeAdvanceRecord>(
                    items: filtered,
                    columns: [
                      EnterpriseColumn(
                        label: 'العامل',
                        cellBuilder: (_, a) => Text(
                          '${a.employeeId ?? "-"} - ${empMap[a.employeeId]?.name ?? "غير متاح"}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'العملية',
                        cellBuilder: (_, a) => Chip(
                          label: Text(a.type == 'take' ? 'سلفة للعامل' : 'سداد سلفة'),
                          backgroundColor: (a.type == 'take' ? colors.danger : colors.save)
                              .withValues(alpha: 0.14),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'الوسيلة',
                        cellBuilder: (_, a) => Text(
                          a.type == 'take'
                              ? 'خزينة يومية'
                              : (a.repayMethod == 'salary' ? 'خصم من الراتب' : 'نقدي للخزينة'),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'المبلغ',
                        numeric: true,
                        cellBuilder: (_, a) => Text(
                          AppFormatters.formatCurrency(a.amount),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, a) => Text(a.date)),
                      EnterpriseColumn(
                        label: 'ملاحظات',
                        cellBuilder: (_, a) => Text(a.notes ?? '-'),
                      ),
                      EnterpriseColumn(
                        label: 'إجراءات',
                        cellBuilder: (ctx, a) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.edit_outlined, color: colors.edit),
                              onPressed: () => _showAdvanceForm(emps, existing: a),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                final ok = await showConfirmActionDialog(
                                  ctx,
                                  title: 'حذف سلفة',
                                  message: 'حذف السلفة وإلغاء تأثيرها من الخزينة والرواتب؟',
                                  isDanger: true,
                                );
                                if (ok) await hrRepo.deleteEmployeeAdvance(a.id);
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
        );
      },
    );
  }
}
