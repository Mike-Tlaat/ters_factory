import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/factory_ledger_calculator.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'treasury_forms.dart';

/// Complete Treasury, Daily Expenses, Cash Wallet Notes & Daily Income screen.
class ExpensesTreasuryScreen extends ConsumerStatefulWidget {
  const ExpensesTreasuryScreen({super.key, this.initialCashWalletMode = false});

  final bool initialCashWalletMode;

  @override
  ConsumerState<ExpensesTreasuryScreen> createState() => _ExpensesTreasuryScreenState();
}

class _ExpensesTreasuryScreenState extends ConsumerState<ExpensesTreasuryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  late DateTime _start;
  late DateTime _end;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    final b = AppFormatters.monthBounds(DateTime.now());
    _start = b.start;
    _end = b.end;
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialCashWalletMode ? 2 : 0,
    );
  }

  @override
  void didUpdateWidget(covariant ExpensesTreasuryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCashWalletMode != widget.initialCashWalletMode) {
      _tabCtrl.animateTo(widget.initialCashWalletMode ? 2 : 0);
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showExpenseForm({
    DailyExpenseRecord? existing,
    required bool isCashWallet,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => ExpenseFormPage(
          existing: existing,
          isCashWallet: isCashWallet,
        ),
      ),
    );
  }

  Future<void> _showIncomeForm({DailyIncomeRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => IncomeFormPage(existing: existing),
      ),
    );
  }

  Future<void> _printPeriodReport(
    List<DailyExpenseRecord> treasuryExpenses,
    List<DailyIncomeRecord> incomes,
    double totalInc,
    double totalExp,
    double net,
  ) async {
    final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: factoryName,
        title: 'تقرير المصروفات والإيرادات اليومية',
        subtitle:
            'الفترة من ${AppFormatters.formatDate(_start)} إلى ${AppFormatters.formatDate(_end)}',
        summaryCards: [
          (label: 'إجمالي الإيرادات', value: AppFormatters.formatCurrency(totalInc)),
          (label: 'إجمالي المصروفات', value: AppFormatters.formatCurrency(totalExp)),
          (label: 'صافي الفترة', value: AppFormatters.formatCurrency(net)),
        ],
        headers: const ['النوع', 'التاريخ', 'البيان', 'المبلغ'],
        rows: [
          ...incomes.map(
            (i) => ['إيراد', i.date, i.notes ?? '-', AppFormatters.formatNumber(i.amount)],
          ),
          ...treasuryExpenses.map(
            (e) => ['مصروف', e.date, e.description, AppFormatters.formatNumber(e.amount)],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;

    final expStream = repo.watchExpensesInRange(_start, _end);
    final incStream = repo.watchIncomeInRange(_start, _end);

    return StreamBuilder<List<DailyExpenseRecord>>(
      stream: expStream,
      builder: (context, expSnap) {
        if (expSnap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل المصروفات: ${expSnap.error}',
            onRetry: () => setState(() {}),
          );
        }
        return StreamBuilder<List<DailyIncomeRecord>>(
          stream: incStream,
          builder: (context, incSnap) {
            if (incSnap.hasError) {
              return ErrorView(
                message: 'تعذر تحميل الإيرادات: ${incSnap.error}',
                onRetry: () => setState(() {}),
              );
            }
            if ((expSnap.connectionState == ConnectionState.waiting && !expSnap.hasData) ||
                (incSnap.connectionState == ConnectionState.waiting && !incSnap.hasData)) {
              return const LoadingView(message: 'جاري تحميل الخزينة...');
            }
            final allExp = expSnap.data ?? const [];
            final allInc = incSnap.data ?? const [];

            final treasuryExp = allExp.where((e) {
              if (FactoryLedgerCalculator.isCashWalletExpense(e.description)) return false;
              return ArabicNormalizer.containsNormalized(e.description, _searchQuery);
            }).toList();

            final cashWalletExp = allExp.where((e) {
              if (!FactoryLedgerCalculator.isCashWalletExpense(e.description)) return false;
              return ArabicNormalizer.containsNormalized(e.description, _searchQuery);
            }).toList();

            final filteredInc = allInc.where((i) {
              return ArabicNormalizer.containsNormalized(i.notes ?? '', _searchQuery);
            }).toList();

            final periodExpSum = treasuryExp.fold<double>(0, (acc, e) => acc + e.amount);
            final periodIncSum = filteredInc.fold<double>(0, (acc, i) => acc + i.amount);
            final periodCashNoteSum = cashWalletExp.fold<double>(0, (acc, e) => acc + e.amount);
            final periodNet = periodIncSum - periodExpSum;

            return NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DateRangeBar(
                          startDate: _start,
                          endDate: _end,
                          searchController: _searchCtrl,
                          searchHint: 'ابحث في البيان أو الملاحظات...',
                          onSearchChanged: (v) => setState(() => _searchQuery = v),
                          onRangeChanged: (s, e) => setState(() {
                            _start = s;
                            _end = e;
                          }),
                          extraActions: [
                            PrimaryButton(
                              label: 'إضافة مصروف',
                              icon: Icons.remove_circle_outline,
                              backgroundColor: colors.danger,
                              onPressed: () => _showExpenseForm(isCashWallet: false),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _showIncomeForm(),
                              icon: Icon(Icons.add_circle_outline, size: 18, color: colors.save),
                              label: const Text('إضافة إيراد'),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'خيارات إضافية',
                              onSelected: (action) {
                                if (action == 'cash_note') {
                                  _showExpenseForm(isCashWallet: true);
                                } else if (action == 'print') {
                                  _printPeriodReport(
                                    treasuryExp,
                                    filteredInc,
                                    periodIncSum,
                                    periodExpSum,
                                    periodNet,
                                  );
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'cash_note',
                                  child: ListTile(
                                    leading: Icon(Icons.note_add_outlined),
                                    title: Text('مصروف كاش (ملاحظة)'),
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'print',
                                  child: ListTile(
                                    leading: Icon(Icons.print_rounded),
                                    title: Text('طباعة التقرير PDF'),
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
                        const SizedBox(height: AppSpacing.sm),
                        LayoutBuilder(
                          builder: (context, kpiConstraints) {
                            final w = kpiConstraints.maxWidth;
                            final cols = w >= 1000 ? 4 : (w >= 540 ? 2 : 1);
                            final cardW = (w - (AppSpacing.sm * (cols - 1))) / cols;
                            return Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                SizedBox(
                                  width: cardW,
                                  child: KpiCard(
                                    title: 'إجمالي إيرادات الفترة',
                                    value: AppFormatters.formatCurrency(periodIncSum),
                                    icon: Icons.trending_up_rounded,
                                    accentColor: colors.save,
                                  ),
                                ),
                                SizedBox(
                                  width: cardW,
                                  child: KpiCard(
                                    title: 'إجمالي مصروفات الخزينة',
                                    value: AppFormatters.formatCurrency(periodExpSum),
                                    icon: Icons.trending_down_rounded,
                                    accentColor: colors.danger,
                                  ),
                                ),
                                SizedBox(
                                  width: cardW,
                                  child: KpiCard(
                                    title: 'صافي الفترة',
                                    value: AppFormatters.formatCurrency(periodNet),
                                    icon: Icons.account_balance_rounded,
                                    accentColor: periodNet >= 0 ? colors.save : colors.danger,
                                  ),
                                ),
                                SizedBox(
                                  width: cardW,
                                  child: KpiCard(
                                    title: 'ملاحظات الكاش (غير مخصومة)',
                                    value: AppFormatters.formatCurrency(periodCashNoteSum),
                                    icon: Icons.sticky_note_2_outlined,
                                    accentColor: colors.warning,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: PinnedTabBarDelegate(
                    TabBar(
                      controller: _tabCtrl,
                      isScrollable: true,
                      tabs: [
                        Tab(text: 'المصروفات اليومية (${treasuryExp.length})'),
                        Tab(text: 'الإيرادات اليومية (${filteredInc.length})'),
                        Tab(text: 'مصاريف الكاش (${cashWalletExp.length})'),
                      ],
                    ),
                  ),
                ),
              ],
              body: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: EnterpriseDataTable<DailyExpenseRecord>(
                        items: treasuryExp,
                        columns: [
                          EnterpriseColumn(
                            label: 'البيان',
                            cellBuilder: (_, e) => Text(e.description),
                          ),
                          EnterpriseColumn(
                            label: 'المبلغ',
                            numeric: true,
                            cellBuilder: (_, e) => Text(
                              AppFormatters.formatCurrency(e.amount),
                              style: TextStyle(color: colors.danger, fontWeight: FontWeight.bold),
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'التاريخ',
                            cellBuilder: (_, e) => Text(e.date),
                          ),
                          EnterpriseColumn(
                            label: 'الارتباط',
                            cellBuilder: (ctx, e) => Chip(
                              label: Text(
                                e.sourceTable ?? 'قيد يدوي',
                                style: Theme.of(ctx).textTheme.labelSmall,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'إجراءات',
                            cellBuilder: (ctx, e) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تعديل',
                                  icon: Icon(Icons.edit_outlined, color: colors.edit),
                                  onPressed: e.sourceTable != null
                                      ? null
                                      : () => _showExpenseForm(existing: e, isCashWallet: false),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: Icon(Icons.delete_outline, color: colors.danger),
                                  onPressed: () async {
                                    try {
                                      final ok = await showConfirmActionDialog(
                                        ctx,
                                        title: 'حذف مصروف',
                                        message: 'هل تريد حذف (${e.description})؟',
                                        isDanger: true,
                                      );
                                      if (ok) {
                                        await repo.deleteExpense(e.id);
                                        if (ctx.mounted) {
                                          showAppToast(
                                            ctx,
                                            message: 'تم حذف المصروف',
                                            actionLabel: e.sourceTable == null ? 'تراجع' : null,
                                            onAction: e.sourceTable == null
                                                ? () => repo.addExpense(
                                                    description: e.description,
                                                    amount: e.amount,
                                                    dateStr: e.date,
                                                  )
                                                : null,
                                          );
                                        }
                                      }
                                    } catch (err) {
                                      if (ctx.mounted) {
                                        showAppToast(
                                          ctx,
                                          message: err.toString().replaceFirst('Bad state: ', ''),
                                          isError: true,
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
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: EnterpriseDataTable<DailyIncomeRecord>(
                        items: filteredInc,
                        columns: [
                          EnterpriseColumn(
                            label: 'البيان / الملاحظات',
                            cellBuilder: (_, i) => Text(i.notes ?? '-'),
                          ),
                          EnterpriseColumn(
                            label: 'المبلغ',
                            numeric: true,
                            cellBuilder: (_, i) => Text(
                              AppFormatters.formatCurrency(i.amount),
                              style: TextStyle(color: colors.save, fontWeight: FontWeight.bold),
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'التاريخ',
                            cellBuilder: (_, i) => Text(i.date),
                          ),
                          EnterpriseColumn(
                            label: 'الارتباط',
                            cellBuilder: (_, i) => Text(i.sourceTable ?? 'يدوي'),
                          ),
                          EnterpriseColumn(
                            label: 'إجراءات',
                            cellBuilder: (ctx, i) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تعديل',
                                  icon: Icon(Icons.edit_outlined, color: colors.edit),
                                  onPressed: i.sourceTable != null
                                      ? null
                                      : () => _showIncomeForm(existing: i),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: Icon(Icons.delete_outline, color: colors.danger),
                                  onPressed: () async {
                                    try {
                                      final ok = await showConfirmActionDialog(
                                        ctx,
                                        title: 'حذف إيراد',
                                        message: 'هل تريد حذف هذا الإيراد؟',
                                        isDanger: true,
                                      );
                                      if (ok) {
                                        await repo.deleteIncome(i.id);
                                        if (ctx.mounted) {
                                          showAppToast(
                                            ctx,
                                            message: 'تم حذف الإيراد',
                                            actionLabel: i.sourceTable == null ? 'تراجع' : null,
                                            onAction: i.sourceTable == null
                                                ? () => repo.addIncome(
                                                    amount: i.amount,
                                                    notes: i.notes ?? '',
                                                    dateStr: i.date,
                                                  )
                                                : null,
                                          );
                                        }
                                      }
                                    } catch (err) {
                                      if (ctx.mounted) {
                                        showAppToast(
                                          ctx,
                                          message: err.toString().replaceFirst('Bad state: ', ''),
                                          isError: true,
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
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: EnterpriseDataTable<DailyExpenseRecord>(
                        items: cashWalletExp,
                        columns: [
                          EnterpriseColumn(
                            label: 'الملاحظة',
                            cellBuilder: (_, e) => Text(
                              FactoryLedgerCalculator.stripCashWalletPrefix(e.description),
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'القيمة',
                            numeric: true,
                            cellBuilder: (_, e) => Text(
                              AppFormatters.formatCurrency(e.amount),
                              style: TextStyle(color: colors.warning, fontWeight: FontWeight.bold),
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'التاريخ',
                            cellBuilder: (_, e) => Text(e.date),
                          ),
                          EnterpriseColumn(
                            label: 'إجراءات',
                            cellBuilder: (ctx, e) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تعديل',
                                  icon: Icon(Icons.edit_outlined, color: colors.edit),
                                  onPressed: () =>
                                      _showExpenseForm(existing: e, isCashWallet: true),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: Icon(Icons.delete_outline, color: colors.danger),
                                  onPressed: () async {
                                    final ok = await showConfirmActionDialog(
                                      ctx,
                                      title: 'حذف ملاحظة كاش',
                                      message: 'هل تريد الحذف؟',
                                      isDanger: true,
                                    );
                                    if (ok) {
                                      await repo.deleteExpense(e.id);
                                      if (ctx.mounted) {
                                        showAppToast(
                                          ctx,
                                          message: 'تم حذف ملاحظة الكاش',
                                          actionLabel: 'تراجع',
                                          onAction: () => repo.addExpense(
                                            description:
                                                FactoryLedgerCalculator.stripCashWalletPrefix(
                                                  e.description,
                                                ),
                                            amount: e.amount,
                                            dateStr: e.date,
                                            isCashWalletNote: true,
                                          ),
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
                    ),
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
