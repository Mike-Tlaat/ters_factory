import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/figma_tokens.dart';
import '../../core/widgets/fx.dart';
import '../../data/database/app_database.dart';
import '../../data/providers/app_providers.dart';
import '../../data/repositories/repositories.dart';
import '../../domain/logic/formatters.dart';

/// Mobile home, built to the Figma frame M-01 "Login + Dashboard".
///
/// Composition, in the design's own order: white header row with the menu on
/// the right and the bell on the left, a 2x2 KPI grid, the quick-actions row,
/// then "آخر الحركات", over the five-item bottom bar.
class MobileHomePage extends ConsumerStatefulWidget {
  const MobileHomePage({super.key, this.onNavigate});

  final ValueChanged<String>? onNavigate;

  @override
  ConsumerState<MobileHomePage> createState() => _MobileHomePageState();
}

class _MobileHomePageState extends ConsumerState<MobileHomePage> {
  String _period = 'today';
  Future<DashboardKpiSummary>? _future;

  Future<DashboardKpiSummary> _summary() {
    return _future ??= ref.read(treasuryRepositoryProvider).loadDashboardSummary(_period);
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(settingsStreamProvider).valueOrNull;
    final String factoryName = setting?.factoryName ?? 'مصنع النور للخياطة';

    return Scaffold(
      backgroundColor: FxColors.background,
      body: Column(
        children: <Widget>[
          _header(factoryName),
          Expanded(
            child: FutureBuilder<DashboardKpiSummary>(
              future: _summary(),
              builder: (BuildContext context, AsyncSnapshot<DashboardKpiSummary> snap) {
                if (snap.hasError) {
                  return const Center(child: Text('تعذر تحميل لوحة التحكم', style: FxType.body));
                }
                if (!snap.hasData) {
                  return const Center(
                    child: SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: FxColors.primary),
                    ),
                  );
                }
                final DashboardKpiSummary data = snap.data!;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(FxSpace.md, FxSpace.sm, FxSpace.md, FxSpace.xl),
                  children: <Widget>[
                    _kpiGrid(data),
                    const SizedBox(height: FxSpace.lg),
                    _quickActions(),
                    const SizedBox(height: FxSpace.lg),
                    _recentMovements(data),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: FxBottomBar(
        currentRoute: '/home',
        onSelect: (String route) => widget.onNavigate?.call(route),
        items: const <FxNavItem>[
          FxNavItem(label: 'الرئيسية', icon: FxGlyph.home, route: '/home'),
          FxNavItem(label: 'المبيعات', icon: FxGlyph.sales, route: '/sales'),
          FxNavItem(label: 'المصانع', icon: FxGlyph.factories, route: '/factories'),
          FxNavItem(label: 'العمال', icon: FxGlyph.employees, route: '/employees'),
          FxNavItem(label: 'المزيد', icon: FxGlyph.more, route: '/more'),
        ],
      ),
    );
  }

  /// White header with the design's soft tinted blobs behind the title.
  Widget _header(String factoryName) {
    return Container(
      color: FxColors.surface,
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -40,
            left: 20,
            child: _blob(120, FxColors.primaryTint.withValues(alpha: 0.55)),
          ),
          Positioned(
            top: 10,
            right: -30,
            child: _blob(90, FxColors.primaryTint.withValues(alpha: 0.4)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              FxSpace.md,
              MediaQuery.paddingOf(context).top + FxSpace.xs,
              FxSpace.md,
              FxSpace.sm,
            ),
            child: Row(
              children: <Widget>[
                Icon(FxGlyph.bell, size: FxIcons.md, color: FxColors.textMuted),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      Text('لوحة التحكم', style: FxType.h3),
                      const SizedBox(height: 1),
                      Text(factoryName, style: FxType.caption),
                    ],
                  ),
                ),
                Icon(FxGlyph.more, size: FxIcons.md, color: FxColors.textStrong),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _kpiGrid(DashboardKpiSummary data) {
    final List<Widget> cards = <Widget>[
      _kpiCard(
        label: 'المحصل اليوم',
        value: AppFormatters.formatNumber(data.treasuryIncome),
        note: '${data.invoiceCount} فاتورة',
        noteColor: FxColors.success,
        icon: FxGlyph.treasury,
        iconColor: FxColors.success,
        iconTint: FxColors.successTint,
      ),
      _kpiCard(
        label: 'إجمالي المبيعات',
        value: AppFormatters.formatNumber(data.salesTotal),
        note: '${data.invoiceCount} فاتورة',
        noteColor: FxColors.primary,
        icon: FxGlyph.trending,
        iconColor: FxColors.primary,
        iconTint: FxColors.primaryTint,
      ),
      _kpiCard(
        label: 'سلف المصنعية',
        value: AppFormatters.formatNumber(data.employeeReceivables),
        note: '${data.activeEmployees} عامل',
        noteColor: FxColors.danger,
        icon: FxGlyph.card,
        iconColor: FxColors.danger,
        iconTint: FxColors.dangerTint,
      ),
      _kpiCard(
        label: 'مدفوعات المصانع',
        value: AppFormatters.formatNumber(data.employeePayables),
        note: '${data.presentToday} حاضر',
        noteColor: FxColors.warning,
        icon: FxGlyph.factories,
        iconColor: FxColors.warning,
        iconTint: FxColors.warningTint,
      ),
    ];

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: cards[0]),
            const SizedBox(width: FxSpace.sm),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: FxSpace.sm),
        Row(
          children: <Widget>[
            Expanded(child: cards[2]),
            const SizedBox(width: FxSpace.sm),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required String note,
    required Color noteColor,
    required IconData icon,
    required Color iconColor,
    required Color iconTint,
  }) {
    return FxCard(
      padding: const EdgeInsets.all(FxSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: iconTint, borderRadius: FxRadius.fieldR),
            child: Icon(icon, size: FxIcons.md, color: iconColor),
          ),
          const SizedBox(width: FxSpace.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(label, style: FxType.caption, textAlign: TextAlign.end),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: FxType.h2,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: FxType.micro.copyWith(color: noteColor),
                  textAlign: TextAlign.end,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActions() {
    const List<(IconData, String, String)> actions = <(IconData, String, String)>[
      (FxGlyph.money, 'مصروف', '/expenses'),
      (FxGlyph.treasury, 'إيراد', '/treasury'),
      (FxGlyph.user, 'حضور', '/attendance'),
      (FxGlyph.download, 'استلام إنتاج', '/production'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: FxSpace.xs),
          child: Text('العمليات السريعة', style: FxType.h3),
        ),
        Row(
          children: actions.map(((IconData, String, String) action) {
            return Expanded(
              child: Column(
                children: <Widget>[
                  InkWell(
                    onTap: () => widget.onNavigate?.call(action.$3),
                    borderRadius: FxRadius.cardR,
                    child: Container(
                      height: 56,
                      width: 56,
                      decoration: BoxDecoration(
                        color: FxColors.surface,
                        borderRadius: FxRadius.cardR,
                        border: Border.all(color: FxColors.border),
                      ),
                      child: Icon(action.$1, size: FxIcons.lg, color: FxColors.primary),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(action.$2, style: FxType.micro.copyWith(color: FxColors.textMuted)),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _recentMovements(DashboardKpiSummary data) {
    final List<Widget> rows = <Widget>[];

    for (final ClientInvoiceRecord invoice in data.recentInvoices.take(2)) {
      rows.add(
        _movementRow(
          title: invoice.clientName.isNotEmpty ? invoice.clientName : 'عميل نقدي',
          subtitle: _dateLabel(invoice.saleDate),
          amount: AppFormatters.formatNumber(invoice.grandTotal),
          icon: FxGlyph.factories,
          iconColor: FxColors.primary,
          iconTint: FxColors.primaryTint,
        ),
      );
    }
    for (final DailyExpenseRecord expense in data.recentExpenses.take(2)) {
      rows.add(
        _movementRow(
          title: expense.description.isEmpty ? 'مصروف خزينة' : expense.description,
          subtitle: _dateLabel(expense.date),
          amount: AppFormatters.formatNumber(expense.amount),
          icon: FxGlyph.money,
          iconColor: FxColors.warning,
          iconTint: FxColors.warningTint,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text('آخر الحركات', style: FxType.h3),
            const Spacer(),
            InkWell(
              onTap: () => widget.onNavigate?.call('/reports'),
              child: Text('عرض الكل', style: FxType.label.copyWith(color: FxColors.primary)),
            ),
          ],
        ),
        const SizedBox(height: FxSpace.xs),
        if (rows.isEmpty)
          FxCard(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: FxSpace.md),
                child: Text('لا توجد حركات بعد', style: FxType.caption),
              ),
            ),
          )
        else
          ...rows,
      ],
    );
  }

  Widget _movementRow({
    required String title,
    required String subtitle,
    required String amount,
    required IconData icon,
    required Color iconColor,
    required Color iconTint,
  }) {
    return FxCard(
      margin: const EdgeInsets.only(bottom: FxSpace.xs),
      padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm, vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(amount, style: FxType.money),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(title, style: FxType.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(subtitle, style: FxType.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: FxSpace.xs),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: iconTint, borderRadius: FxRadius.fieldR),
            child: Icon(icon, size: FxIcons.md, color: iconColor),
          ),
        ],
      ),
    );
  }

  String _dateLabel(String raw) {
    final DateTime? parsed = DateTime.tryParse(raw);
    return parsed == null ? raw : AppFormatters.formatDate(parsed);
  }
}
