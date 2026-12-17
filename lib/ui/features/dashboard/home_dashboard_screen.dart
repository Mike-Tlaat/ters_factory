import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/google_drive_sync_service.dart';
import '../../../domain/logic/factory_ledger_calculator.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/kpi_card.dart';
import '../sync/sync_center_screen.dart';

/// Executive Overview Dashboard matching `home.php` period filters (`today`, `week`, `month`).
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  String _period = 'today';
  Future<DashboardKpiSummary>? _summaryFuture;
  Object? _lastDbRef;

  Future<DashboardKpiSummary> _ensureSummaryFuture() {
    final db = ref.read(databaseProvider);
    if (_summaryFuture == null || !identical(_lastDbRef, db)) {
      _lastDbRef = db;
      _summaryFuture = ref.read(treasuryRepositoryProvider).loadDashboardSummary(_period);
    }
    return _summaryFuture!;
  }

  void _refreshSummary() {
    if (!mounted) return;
    setState(() {
      _lastDbRef = ref.read(databaseProvider);
      _summaryFuture = ref.read(treasuryRepositoryProvider).loadDashboardSummary(_period);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Re-trigger load when database instance swaps (e.g., after restore)
    ref.watch(databaseProvider);
    final syncState = ref.watch(googleDriveSyncProvider);
    final colors = context.erpColors;
    final theme = Theme.of(context);

    return FutureBuilder<DashboardKpiSummary>(
      future: _ensureSummaryFuture(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(
            message: 'تعذر تحميل مؤشرات لوحة التحكم',
            onRetry: _refreshSummary,
          );
        }
        if (!snapshot.hasData) {
          return const LoadingView(message: 'جاري تحميل لوحة المؤشرات...');
        }
        final data = snapshot.data!;

        return RefreshIndicator(
          onRefresh: () async => _refreshSummary(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Period Switcher & Quick Cloud Status
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'الفترة المحاسبية:',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'today', label: Text('اليوم')),
                                ButtonSegment(value: 'week', label: Text('الأسبوع (من السبت)')),
                                ButtonSegment(value: 'month', label: Text('هذا الشهر')),
                              ],
                              selected: {_period},
                              onSelectionChanged: (s) {
                                _period = s.first;
                                _refreshSummary();
                              },
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              avatar: Icon(
                                syncState.isConnected
                                    ? Icons.cloud_done_rounded
                                    : Icons.cloud_off_rounded,
                                size: 18,
                                color: syncState.isConnected ? colors.save : colors.warning,
                              ),
                              label: Text(
                                syncState.lastSyncedAt != null
                                    ? 'آخر مزامنة: ${AppFormatters.formatDate(syncState.lastSyncedAt!)}'
                                    : 'اضغط للمزامنة السحابية',
                              ),
                              onPressed: () => triggerOneClickDriveSync(
                                context,
                                ref,
                                onNeedsConfig: () => context.go('/sync'),
                              ),
                            ),
                            IconButton(
                              tooltip: 'تحديث الإحصائيات',
                              onPressed: _refreshSummary,
                              icon: const Icon(Icons.refresh_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Primary KPI Grid
                LayoutBuilder(
                  builder: (context, constraints) {
                    const double spacing = 12;
                    final int crossCount = constraints.maxWidth >= 1020
                        ? 4
                        : (constraints.maxWidth >= 540 ? 2 : 1);
                    final double itemWidth =
                        (constraints.maxWidth - (spacing * (crossCount - 1))) / crossCount;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        SizedBox(
                          width: itemWidth,
                          child: KpiCard(
                            title: 'رصيد الخزينة الفعلي',
                            value: AppFormatters.formatCurrency(data.treasuryRemaining),
                            icon: Icons.account_balance_wallet_rounded,
                            accentColor: data.treasuryRemaining >= 0 ? colors.save : colors.danger,
                            trendLabel: data.periodLabel,
                            subtitle:
                                'وارد: ${AppFormatters.formatNumber(data.treasuryIncome)} | منصرف: ${AppFormatters.formatNumber(data.treasuryExpenses)}',
                            onTap: () => context.go('/expenses'),
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: KpiCard(
                            title: 'الحضور اليومي للعمال',
                            value: '${data.presentToday} / ${data.activeEmployees}',
                            icon: Icons.fingerprint_rounded,
                            accentColor: theme.colorScheme.primary,
                            trendLabel:
                                '${AppFormatters.formatNumber(data.attendanceRatePercent, decimals: 1)}%',
                            subtitle: 'إجازة مدفوعة اليوم: ${data.paidLeaveToday} عامل',
                            onTap: () => context.go('/attendance'),
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: KpiCard(
                            title: 'إجمالي المبيعات (${data.periodLabel})',
                            value: AppFormatters.formatCurrency(data.salesTotal),
                            icon: Icons.point_of_sale_rounded,
                            accentColor: colors.info,
                            trendLabel: '${data.invoiceCount} فاتورة',
                            subtitle: 'فواتير العملاء العاديين والخاصة',
                            onTap: () => context.go('/sales'),
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: KpiCard(
                            title: 'صافي سلف العمال',
                            value: AppFormatters.formatCurrency(data.employeeReceivables),
                            icon: Icons.payments_rounded,
                            accentColor: colors.warning,
                            trendLabel: 'لنا على العمال',
                            subtitle:
                                'علينا للعمال: ${AppFormatters.formatCurrency(data.employeePayables)}',
                            onTap: () => context.go('/employee-advances'),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),

                // Quick Operations Bar
                AppCard(
                  compact: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'الوصول السريع للعمليات اليومية',
                        subtitle: 'اختصارات لأهم شاشات التشغيل اليومي',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => context.go('/expenses'),
                            icon: const Icon(Icons.add_card_rounded, size: 18),
                            label: const Text('مصروف / إيراد خزينة'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/attendance'),
                            icon: const Icon(Icons.fingerprint, size: 18),
                            label: const Text('تسجيل حضور أو استيراد Excel'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/factories'),
                            icon: const Icon(Icons.factory_outlined, size: 18),
                            label: const Text('إدارة المصانع'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/salaries'),
                            icon: const Icon(Icons.account_balance_rounded, size: 18),
                            label: const Text('كشوف الرواتب'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/sales'),
                            icon: const Icon(Icons.receipt_long_rounded, size: 18),
                            label: const Text('فواتير المبيعات'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/reports/overall'),
                            icon: const Icon(Icons.analytics_outlined, size: 18),
                            label: const Text('الملخص الإجمالي'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Analytics Chart + Low Stock & Recent Lists
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool twoCol = constraints.maxWidth >= 980;
                    final chartCard = Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'التدفق النقدي للخزينة (آخر 7 أيام)',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'مقارنة الإيرادات (أخضر) بالمصروفات الفعلية (أحمر) دون احتساب بنود مصاريف الكاش',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 230,
                              child: _CashFlowBarChart(
                                points: data.cashFlowChartPoints,
                                incomeColor: colors.save,
                                expenseColor: colors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );

                    final lowStockCard = Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: colors.warning),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'تنبيهات انخفاض المخزون (≤ 10)',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go('/products'),
                                  child: const Text('عرض الكل'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (data.lowStockProducts.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: Center(child: Text('جميع المنتجات متوفرة بكميات آمنة')),
                              )
                            else
                              ...data.lowStockProducts.map(
                                (p) => ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 15,
                                    backgroundColor: colors.danger.withValues(alpha: 0.14),
                                    child: Text(
                                      '${p.quantity}',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: colors.danger,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(p.name),
                                  subtitle: Text('الكود: ${p.productCode ?? "-"}'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );

                    if (twoCol) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: chartCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 2, child: lowStockCard),
                        ],
                      );
                    }
                    return Column(
                      children: [chartCard, const SizedBox(height: 16), lowStockCard],
                    );
                  },
                ),

                const SizedBox(height: 16),

                // Recent Invoices & Recent Expenses
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool twoCol = constraints.maxWidth >= 980;
                    final recentInvCard = Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'أحدث فواتير المبيعات',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go('/sales'),
                                  child: const Text('المبيعات'),
                                ),
                              ],
                            ),
                            if (data.recentInvoices.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(child: Text('لا توجد فواتير مسجلة حتى الآن')),
                              )
                            else
                              ...data.recentInvoices.map(
                                (inv) => ListTile(
                                  dense: true,
                                  title: Text('${inv.clientName} (فاتورة #${inv.id})'),
                                  subtitle: Text(inv.saleDate),
                                  trailing: Text(
                                    AppFormatters.formatCurrency(inv.grandTotal),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: colors.save,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );

                    final recentExpCard = Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'أحدث المصروفات المسجلة',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go('/expenses'),
                                  child: const Text('الخزينة'),
                                ),
                              ],
                            ),
                            if (data.recentExpenses.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(child: Text('لا توجد مصروفات مسجلة حتى الآن')),
                              )
                            else
                              ...data.recentExpenses.map((e) {
                                final isCashNote = FactoryLedgerCalculator.isCashWalletExpense(
                                  e.description,
                                );
                                return ListTile(
                                  dense: true,
                                  title: Text(e.description),
                                  subtitle: Text(e.date),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isCashNote)
                                        Container(
                                          margin: const EdgeInsetsDirectional.only(end: 6),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.warning.withValues(alpha: 0.15),
                                            borderRadius: AppRadius.chip,
                                          ),
                                          child: Text(
                                            'كاش',
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: colors.warning,
                                            ),
                                          ),
                                        ),
                                      Text(
                                        AppFormatters.formatCurrency(e.amount),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: isCashNote ? colors.warning : colors.danger,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    );

                    if (twoCol) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: recentInvCard),
                          const SizedBox(width: 16),
                          Expanded(child: recentExpCard),
                        ],
                      );
                    }
                    return Column(
                      children: [recentInvCard, const SizedBox(height: 16), recentExpCard],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CashFlowBarChart extends StatelessWidget {
  const _CashFlowBarChart({
    required this.points,
    required this.incomeColor,
    required this.expenseColor,
  });

  final List<({String label, double income, double expense})> points;
  final Color incomeColor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    double maxY = 100;
    for (final pt in points) {
      if (pt.income > maxY) maxY = pt.income;
      if (pt.expense > maxY) maxY = pt.expense;
    }
    maxY *= 1.15;

    return BarChart(
      BarChartData(
        maxY: maxY,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs + 2),
                  child: Text(
                    points[idx].label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: points.asMap().entries.map((entry) {
          final i = entry.key;
          final pt = entry.value;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: pt.income,
                color: incomeColor,
                width: 10,
                borderRadius: AppRadius.chip,
              ),
              BarChartRodData(
                toY: pt.expense,
                color: expenseColor,
                width: 10,
                borderRadius: AppRadius.chip,
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
