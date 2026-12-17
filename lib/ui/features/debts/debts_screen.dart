import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'debt_forms.dart';

/// Unified Debts & Receivables overview across both Sewing Factories and Suppliers.
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  String _typeFilter = 'all'; // 'all' | 'factory' | 'supplier'
  String _balanceFilter = 'all'; // 'all' | 'receivable' | 'debt'
  String _search = '';

  Future<void> _openEntityDetails(UnifiedDebtEntity entity) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DebtDetailPage(entity: entity),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final repo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;

    return FutureBuilder<List<UnifiedDebtEntity>>(
      future: repo.getUnifiedDebtEntities(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل الديون والمستحقات',
            onRetry: () => setState(() {}),
          );
        }
        if (!snap.hasData) {
          return const LoadingView(message: 'جاري تحميل الأرصدة...');
        }
        final all = snap.data!;
        final filtered = all.where((e) {
          if (_typeFilter != 'all' && e.entityType != _typeFilter) return false;
          if (_balanceFilter == 'receivable' && e.balance <= 0) return false;
          if (_balanceFilter == 'debt' && e.balance >= 0) return false;
          return ArabicNormalizer.containsNormalized(e.name, _search);
        }).toList();

        double totalReceivables = 0;
        double totalDebts = 0;
        for (final e in all) {
          if (e.balance > 0) {
            totalReceivables += e.balance;
          } else if (e.balance < 0) {
            totalDebts += e.balance.abs();
          }
        }
        final net = totalReceivables - totalDebts;

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, kpiConstraints) {
                    final w = kpiConstraints.maxWidth;
                    final cols = w >= 850 ? 3 : (w >= 520 ? 2 : 1);
                    final cardW = (w - (12 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: cardW,
                          child: KpiCard(
                            title: 'إجمالي مستحقات لنا (عند الغير)',
                            value: AppFormatters.formatCurrency(totalReceivables),
                            icon: Icons.call_received_rounded,
                            accentColor: colors.save,
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: KpiCard(
                            title: 'إجمالي ديون علينا (للغير)',
                            value: AppFormatters.formatCurrency(totalDebts),
                            icon: Icons.call_made_rounded,
                            accentColor: colors.danger,
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: KpiCard(
                            title: 'صافي الموقف المالي',
                            value: AppFormatters.formatCurrency(net),
                            icon: Icons.balance_rounded,
                            accentColor: net >= 0 ? colors.save : colors.danger,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  compact: true,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            hintText: 'بحث باسم الجهة...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'all', label: Text('الكل')),
                          ButtonSegment(value: 'factory', label: Text('مصانع')),
                          ButtonSegment(value: 'supplier', label: Text('موردين')),
                        ],
                        selected: {_typeFilter},
                        onSelectionChanged: (s) => setState(() => _typeFilter = s.first),
                      ),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'all', label: Text('كل الأرصدة')),
                          ButtonSegment(value: 'receivable', label: Text('لنا')),
                          ButtonSegment(value: 'debt', label: Text('علينا')),
                        ],
                        selected: {_balanceFilter},
                        onSelectionChanged: (s) => setState(() => _balanceFilter = s.first),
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
                              title: 'تقرير الديون والمستحقات الموحد',
                              summaryCards: [
                                (
                                  label: 'لنا عند الغير',
                                  value: AppFormatters.formatCurrency(totalReceivables),
                                ),
                                (
                                  label: 'علينا للغير',
                                  value: AppFormatters.formatCurrency(totalDebts),
                                ),
                                (label: 'الصافي', value: AppFormatters.formatCurrency(net)),
                              ],
                              headers: const [
                                'الجهة',
                                'النوع',
                                'مدفوعات',
                                'مسحوبات',
                                'الحالة',
                                'الصافي',
                              ],
                              rows: filtered
                                  .map(
                                    (e) => [
                                      e.name,
                                      e.entityType == 'factory' ? 'مصنع' : 'مورد',
                                      AppFormatters.formatNumber(e.totalDeposits),
                                      AppFormatters.formatNumber(e.totalWithdrawals),
                                      e.balance >= 0 ? 'مستحق لنا' : 'دين علينا',
                                      AppFormatters.formatNumber(e.balance.abs()),
                                    ],
                                  )
                                  .toList(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.print),
                        label: const Text('طباعة التقرير'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<UnifiedDebtEntity>(
                  items: filtered,
                  emptyIcon: Icons.balance_outlined,
                  emptyMessage: 'لا توجد أرصدة أو جهات مطابقة',
                  onRowTap: _openEntityDetails,
                  mobileCardBuilder: (ctx, e) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${e.name} • ${e.entityType == 'factory' ? 'مصنع' : 'مورد'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        e.balance >= 0
                            ? 'مستحق لنا: ${AppFormatters.formatCurrency(e.balance)}'
                            : 'دين علينا: ${AppFormatters.formatCurrency(e.balance.abs())}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: e.balance >= 0 ? colors.save : colors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(
                      label: 'النوع',
                      cellBuilder: (_, e) => Chip(
                        label: Text(e.entityType == 'factory' ? 'مصنع' : 'مورد'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'الاسم',
                      cellBuilder: (_, e) =>
                          Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(label: 'الهاتف', cellBuilder: (_, e) => Text(e.phone)),
                    EnterpriseColumn(
                      label: 'إجمالي الإيداعات',
                      numeric: true,
                      cellBuilder: (_, e) => Text(AppFormatters.formatCurrency(e.totalDeposits)),
                    ),
                    EnterpriseColumn(
                      label: 'إجمالي السحب/السداد',
                      numeric: true,
                      cellBuilder: (_, e) => Text(AppFormatters.formatCurrency(e.totalWithdrawals)),
                    ),
                    EnterpriseColumn(
                      label: 'صافي الرصيد',
                      numeric: true,
                      cellBuilder: (_, e) => Text(
                        e.balance >= 0
                            ? 'لنا: ${AppFormatters.formatCurrency(e.balance)}'
                            : 'علينا: ${AppFormatters.formatCurrency(e.balance.abs())}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: e.balance >= 0 ? colors.save : colors.danger,
                        ),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'تفاصيل',
                      cellBuilder: (_, e) => TextButton.icon(
                        onPressed: () => _openEntityDetails(e),
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: const Text('الحركات'),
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
