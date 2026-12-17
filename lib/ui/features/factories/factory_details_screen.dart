import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/pinned_tab_bar_delegate.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'factory_detail_forms.dart';

/// Complete Financial & Production Hub for one Sewing Factory (`factory_details.php`).
class FactoryDetailsScreen extends ConsumerStatefulWidget {
  const FactoryDetailsScreen({super.key, required this.factoryId, this.initialSection});

  final int factoryId;
  final int? initialSection;

  @override
  ConsumerState<FactoryDetailsScreen> createState() => _FactoryDetailsScreenState();
}

class _FactoryDetailsScreenState extends ConsumerState<FactoryDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  DateTime? _start;
  DateTime? _end;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 6,
      initialIndex: (widget.initialSection ?? 0).clamp(0, 5),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() {});
  }

  Future<void> _showOutputForm({FactoryOutputRecord? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FactoryOutputFormPage(
          factoryId: widget.factoryId,
          existing: existing,
        ),
      ),
    );
    if (saved == true) _reload();
  }

  Future<void> _showReturnForm({FactoryReturnRecord? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FactoryReturnFormPage(
          factoryId: widget.factoryId,
          existing: existing,
        ),
      ),
    );
    if (saved == true) _reload();
  }

  Future<void> _showAdvanceForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FactoryAdvanceFormPage(factoryId: widget.factoryId),
      ),
    );
    if (saved == true) _reload();
  }

  Future<void> _showRewardOrDiscountForm({required bool isReward}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FactoryRewardDiscountFormPage(
          factoryId: widget.factoryId,
          isReward: isReward,
        ),
      ),
    );
    if (saved == true) _reload();
  }

  Future<void> _showDifferenceForm(FactoryLedgerSnapshot snap) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FactoryDifferenceFormPage(factoryId: widget.factoryId),
      ),
    );
    if (saved == true) _reload();
  }

  void _openOperationSummary(String operation) {
    final month = AppFormatters.monthBounds(DateTime.now());
    final start = _start ?? month.start;
    final end = _end ?? month.end;
    context.go(
      Uri(
        path: '/factories/detail/${widget.factoryId}/$operation/summary',
        queryParameters: {
          'summary_start_date': AppFormatters.formatDate(start),
          'summary_end_date': AppFormatters.formatDate(end),
        },
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final mfgRepo = ref.watch(manufacturingRepositoryProvider);
    final treasuryRepo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;
    final now = DateTime.now();

    return FutureBuilder<FactoryLedgerSnapshot>(
      future: mfgRepo.getFactoryLedger(widget.factoryId, start: _start, end: _end),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 46, color: colors.danger),
                  const SizedBox(height: 12),
                  Text(
                    snap.error.toString().replaceFirst('Bad state: ', ''),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => context.go('/factories'),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('العودة للمصانع'),
                      ),
                      FilledButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final data = snap.data!;

        return NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: widget.initialSection == null
                                  ? 'عودة للمصانع'
                                  : 'عودة لتفاصيل المصنع',
                              icon: const Icon(Icons.arrow_back),
                              onPressed: () => context.go(
                                widget.initialSection == null
                                    ? '/factories'
                                    : '/factories/detail/${widget.factoryId}',
                              ),
                            ),
                            Flexible(
                              child: Text(
                                widget.initialSection == null
                                    ? 'حساب مصنع: ${data.factory.name}'
                                    : '${_sectionTitle(widget.initialSection!)} - ${data.factory.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            PopupMenuButton<int>(
                              tooltip: 'لوحة تحكم وعمليات المصنع',
                              onSelected: (section) => context.go(
                                '/factories/detail/${widget.factoryId}/${_sectionRoute(section)}',
                              ),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 0, child: Text('الخروج (الصادر للمصنع)')),
                                PopupMenuItem(value: 1, child: Text('الرجوع (الوارد الجاهز)')),
                                PopupMenuItem(
                                  value: 5,
                                  child: Text('حساب الفروق بين الخروج والرجوع'),
                                ),
                                PopupMenuItem(value: 2, child: Text('كشف سُلف ورصيد المصنع')),
                                PopupMenuItem(value: 3, child: Text('مكافآت وحوافز المصنع')),
                                PopupMenuItem(value: 4, child: Text('سُلف الخزينة')),
                              ],
                              child: OutlinedButton.icon(
                                onPressed: null,
                                icon: Icon(Icons.precision_manufacturing_outlined),
                                label: Text('عمليات المصنع'),
                              ),
                            ),
                            if (_start != null)
                              TextButton.icon(
                                onPressed: () => setState(() {
                                  _start = null;
                                  _end = null;
                                }),
                                icon: const Icon(Icons.clear),
                                label: const Text('عرض كل التواريخ'),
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
                                    title: 'كشف حساب مصنع: ${data.factory.name}',
                                    summaryCards: [
                                      (
                                        label: 'إجمالي الراجع',
                                        value: AppFormatters.formatCurrency(data.returnsTotalValue),
                                      ),
                                      (
                                        label: 'المكافآت',
                                        value: AppFormatters.formatCurrency(data.rewardsTotal),
                                      ),
                                      (
                                        label: 'السلف والخيوط',
                                        value: AppFormatters.formatCurrency(data.advancesTotal),
                                      ),
                                      (
                                        label: 'صافي المستحق للمصنع',
                                        value: AppFormatters.formatCurrency(data.netPayable),
                                      ),
                                    ],
                                    headers: const [
                                      'التاريخ',
                                      'الصنف (راجع)',
                                      'الكمية',
                                      'سعر الوحدة',
                                      'الإجمالي',
                                    ],
                                    rows: data.returns
                                        .map(
                                          (r) => [
                                            r.date,
                                            r.itemName,
                                            '${r.quantity}',
                                            AppFormatters.formatNumber(r.pricePerUnit),
                                            AppFormatters.formatNumber(r.quantity * r.pricePerUnit),
                                          ],
                                        )
                                        .toList(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.print),
                              label: const Text('طباعة كشف PDF'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (widget.initialSection != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (var index = 0; index < 6; index++)
                            if (index != widget.initialSection)
                              OutlinedButton(
                                onPressed: () => context.go(
                                  '/factories/detail/${widget.factoryId}/${_sectionRoute(index)}',
                                ),
                                child: Text(_sectionTitle(index)),
                              ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    if (_start != null && _end != null)
                      DateRangeBar(
                        startDate: _start!,
                        endDate: _end!,
                        onRangeChanged: (s, e) => setState(() {
                          _start = s;
                          _end = e;
                        }),
                      )
                    else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ActionChip(
                          avatar: const Icon(Icons.date_range, size: 17),
                          label: const Text('تصفية بالتاريخ (الشهر الحالي)'),
                          onPressed: () {
                            final b = AppFormatters.monthBounds(now);
                            setState(() {
                              _start = b.start;
                              _end = b.end;
                            });
                          },
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    LayoutBuilder(
                      builder: (context, kpiConstraints) {
                        final w = kpiConstraints.maxWidth;
                        final cols = w >= 1050 ? 5 : (w >= 680 ? 3 : (w >= 420 ? 2 : 1));
                        final cardW = (w - (AppSpacing.sm * (cols - 1))) / cols;
                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            SizedBox(
                              width: cardW,
                              child: KpiCard(
                                title: 'الراجع (+)',
                                value: AppFormatters.formatCurrency(data.returnsTotalValue),
                                icon: Icons.assignment_return_outlined,
                                accentColor: colors.info,
                              ),
                            ),
                            SizedBox(
                              width: cardW,
                              child: KpiCard(
                                title: 'المكافآت (+)',
                                value: AppFormatters.formatCurrency(data.rewardsTotal),
                                icon: Icons.emoji_events_outlined,
                                accentColor: colors.save,
                              ),
                            ),
                            SizedBox(
                              width: cardW,
                              child: KpiCard(
                                title: 'السلف والخيوط (-)',
                                value: AppFormatters.formatCurrency(data.advancesTotal),
                                icon: Icons.money_off,
                                accentColor: colors.warning,
                              ),
                            ),
                            SizedBox(
                              width: cardW,
                              child: KpiCard(
                                title: 'الخصومات (-)',
                                value: AppFormatters.formatCurrency(data.discountsTotal),
                                icon: Icons.remove_circle_outline,
                                accentColor: colors.danger,
                              ),
                            ),
                            SizedBox(
                              width: cardW,
                              child: KpiCard(
                                title: 'صافي المستحق للمصنع',
                                value: AppFormatters.formatCurrency(data.netPayable),
                                icon: Icons.account_balance_wallet,
                                accentColor: data.netPayable >= 0 ? colors.save : colors.danger,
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
            if (widget.initialSection == null)
              SliverPersistentHeader(
                pinned: true,
                delegate: PinnedTabBarDelegate(
                  TabBar(
                    controller: _tabCtrl,
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'الخوارج (${data.outputs.length})'),
                      Tab(text: 'الراجع (${data.returns.length})'),
                      Tab(text: 'السلف والخيوط (${data.advances.length})'),
                      Tab(
                        text: 'المكافآت والخصومات (${data.rewards.length + data.discounts.length})',
                      ),
                      Tab(text: 'سلف الخزينة (${data.cashAdvances.length})'),
                      Tab(text: 'فروق وملاحظات وأسعار (${data.differences.length})'),
                    ],
                  ),
                ),
              ),
          ],
          body: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: TabBarView(
              controller: _tabCtrl,
              physics: widget.initialSection == null ? null : const NeverScrollableScrollPhysics(),
              children: [
                // Outputs
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _showOutputForm(),
                            icon: const Icon(Icons.add),
                            label: const Text('تسجيل خوارج جديدة'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openOperationSummary('outputs'),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('عرض السجلات في صفحة مستقلة'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      EnterpriseDataTable<FactoryOutputRecord>(
                        items: data.outputs,
                        columns: [
                          EnterpriseColumn(label: 'الصنف', cellBuilder: (_, o) => Text(o.itemName)),
                          EnterpriseColumn(
                            label: 'الكمية',
                            numeric: true,
                            cellBuilder: (_, o) => Text('${o.quantity} قطعة'),
                          ),
                          EnterpriseColumn(
                            label: 'الخامة المرفقة',
                            cellBuilder: (_, o) => Text(o.materialType ?? '-'),
                          ),
                          EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, o) => Text(o.date)),
                          EnterpriseColumn(
                            label: 'إجراءات',
                            cellBuilder: (_, o) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.edit_outlined, color: colors.edit),
                                  onPressed: () => _showOutputForm(existing: o),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline, color: colors.danger),
                                  onPressed: () async {
                                    await mfgRepo.deleteFactoryOutput(o.id);
                                    _reload();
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

                // Returns
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _showReturnForm(),
                            icon: const Icon(Icons.add),
                            label: const Text('تسجيل راجع مستلم'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openOperationSummary('returns'),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('عرض السجلات في صفحة مستقلة'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      EnterpriseDataTable<FactoryReturnRecord>(
                        items: data.returns,
                        columns: [
                          EnterpriseColumn(label: 'الصنف', cellBuilder: (_, r) => Text(r.itemName)),
                          EnterpriseColumn(
                            label: 'الكمية',
                            numeric: true,
                            cellBuilder: (_, r) => Text('${r.quantity}'),
                          ),
                          EnterpriseColumn(
                            label: 'سعر القطعة',
                            numeric: true,
                            cellBuilder: (_, r) =>
                                Text(AppFormatters.formatCurrency(r.pricePerUnit)),
                          ),
                          EnterpriseColumn(
                            label: 'الإجمالي',
                            numeric: true,
                            cellBuilder: (_, r) => Text(
                              AppFormatters.formatCurrency(r.quantity * r.pricePerUnit),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, r) => Text(r.date)),
                          EnterpriseColumn(
                            label: 'إجراءات',
                            cellBuilder: (_, r) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.edit_outlined, color: colors.edit),
                                  onPressed: () => _showReturnForm(existing: r),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline, color: colors.danger),
                                  onPressed: () async {
                                    await mfgRepo.deleteFactoryReturn(r.id);
                                    _reload();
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

                // Advances (Thread/Cash inside factory ledger)
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilledButton.icon(
                          onPressed: _showAdvanceForm,
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة سلفة / خيط / أستك'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      EnterpriseDataTable<FactoryAdvanceRecord>(
                        items: data.advances,
                        columns: [
                          EnterpriseColumn(
                            label: 'النوع',
                            cellBuilder: (_, a) =>
                                Text(a.type == 'cash' ? 'سلفة نقدية' : (a.threadColor ?? 'خيط')),
                          ),
                          EnterpriseColumn(
                            label: 'القيمة الإجمالية',
                            numeric: true,
                            cellBuilder: (_, a) {
                              final total = a.type == 'cash'
                                  ? (a.cashAmount ?? 0)
                                  : ((a.threadQuantity ?? 0) * (a.threadPricePerKg ?? 0));
                              return Text(AppFormatters.formatCurrency(total));
                            },
                          ),
                          EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, a) => Text(a.date)),
                          EnterpriseColumn(
                            label: 'ملاحظات',
                            cellBuilder: (_, a) => Text(a.notes ?? '-'),
                          ),
                          EnterpriseColumn(
                            label: 'حذف',
                            cellBuilder: (_, a) => IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                await mfgRepo.deleteFactoryAdvance(a.id);
                                _reload();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Rewards & Discounts
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: colors.save),
                            onPressed: () => _showRewardOrDiscountForm(isReward: true),
                            icon: const Icon(Icons.emoji_events),
                            label: const Text('إضافة مكافأة'),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: colors.danger),
                            onPressed: () => _showRewardOrDiscountForm(isReward: false),
                            icon: const Icon(Icons.money_off),
                            label: const Text('إضافة خصم'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ...data.rewards.map(
                        (r) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.add_circle, color: colors.save),
                            title: Text('مكافأة: ${AppFormatters.formatCurrency(r.amount)}'),
                            subtitle: Text('${r.date} • ${r.notes ?? ""}'),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                await mfgRepo.deleteFactoryReward(r.id);
                                _reload();
                              },
                            ),
                          ),
                        ),
                      ),
                      ...data.discounts.map(
                        (d) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.remove_circle, color: colors.danger),
                            title: Text('خصم: ${AppFormatters.formatCurrency(d.amount)}'),
                            subtitle: Text('${d.date} • ${d.notes ?? ""}'),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                await mfgRepo.deleteFactoryDiscount(d.id);
                                _reload();
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Factory Cash Advances synced with Treasury
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilledButton.icon(
                          onPressed: () async {
                            final saved = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => FactoryCashAdvanceFormPage(
                                  factoryId: widget.factoryId,
                                ),
                              ),
                            );
                            if (saved == true) _reload();
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة سلفة خزينة'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      EnterpriseDataTable<FactoryCashAdvanceRecord>(
                        items: data.cashAdvances,
                        columns: [
                          EnterpriseColumn(
                            label: 'النوع',
                            cellBuilder: (_, c) =>
                                Text(c.type == 'withdrawal' ? 'سداد/استرداد' : 'سلفة للمصنع'),
                          ),
                          EnterpriseColumn(
                            label: 'المبلغ',
                            numeric: true,
                            cellBuilder: (_, c) => Text(AppFormatters.formatCurrency(c.amount)),
                          ),
                          EnterpriseColumn(
                            label: 'الخزينة',
                            cellBuilder: (_, c) =>
                                Text(c.repayMethod == 'daily' ? 'مربوط بالخزينة' : 'دفتري'),
                          ),
                          EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, c) => Text(c.date)),
                          EnterpriseColumn(
                            label: 'حذف',
                            cellBuilder: (_, c) => IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                await treasuryRepo.deleteFactoryCashAdvance(c.id);
                                _reload();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Differences + Notes + Specific Prices
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _showDifferenceForm(data),
                            icon: const Icon(Icons.compare_arrows),
                            label: const Text('حساب فرق خوارج / راجع'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final saved = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => FactoryNoteFormPage(
                                    factoryId: widget.factoryId,
                                  ),
                                ),
                              );
                              if (saved == true) _reload();
                            },
                            icon: const Icon(Icons.note_add_outlined),
                            label: const Text('إضافة ملاحظة'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final saved = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => FactorySpecificPriceFormPage(
                                    factoryId: widget.factoryId,
                                    factoryName: data.factory.name,
                                  ),
                                ),
                              );
                              if (saved == true) _reload();
                            },
                            icon: const Icon(Icons.price_check_outlined),
                            label: const Text('تخصيص سعر صنف'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      EnterpriseDataTable<FactoryDifferenceRecord>(
                        items: data.differences,
                        emptyMessage: 'لا توجد سجلات فروقات بعد',
                        columns: [
                          EnterpriseColumn(label: 'الصنف', cellBuilder: (_, d) => Text(d.itemName)),
                          EnterpriseColumn(
                            label: 'خوارج',
                            numeric: true,
                            cellBuilder: (_, d) => Text('${d.outputQuantity}'),
                          ),
                          EnterpriseColumn(
                            label: 'راجع',
                            numeric: true,
                            cellBuilder: (_, d) => Text('${d.returnQuantity}'),
                          ),
                          EnterpriseColumn(
                            label: 'الفرق',
                            numeric: true,
                            cellBuilder: (_, d) => Text(
                              '${d.difference}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: d.difference == 0 ? colors.save : colors.danger,
                              ),
                            ),
                          ),
                          EnterpriseColumn(
                            label: 'حذف',
                            cellBuilder: (_, d) => IconButton(
                              icon: Icon(Icons.delete_outline, color: colors.danger),
                              onPressed: () async {
                                await mfgRepo.deleteFactoryDifference(d.id);
                                _reload();
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (data.notes.isNotEmpty)
                        Card(
                          child: Column(
                            children: data.notes
                                .map(
                                  (n) => ListTile(
                                    leading: const Icon(Icons.sticky_note_2_outlined),
                                    title: Text(n.note),
                                    subtitle: Text(n.date),
                                    trailing: IconButton(
                                      icon: Icon(Icons.delete_outline, color: colors.danger),
                                      onPressed: () async {
                                        await mfgRepo.deleteFactoryNote(n.id);
                                        _reload();
                                      },
                                    ),
                                  ),
                                )
                                .toList(),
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
  }

  static String _sectionTitle(int section) => switch (section) {
    0 => 'الخروج (الصادر)',
    1 => 'الرجوع (الوارد)',
    2 => 'كشف سُلف ورصيد المصنع',
    3 => 'المكافآت والخصومات',
    4 => 'سلف الخزينة',
    _ => 'حساب الفروق بين الخروج والرجوع',
  };

  static String _sectionRoute(int section) => switch (section) {
    0 => 'outputs',
    1 => 'returns',
    2 => 'advances',
    3 => 'rewards',
    4 => 'cash-advances',
    _ => 'differences',
  };
}
