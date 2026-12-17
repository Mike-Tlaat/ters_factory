import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import 'factory_forms.dart';

/// Partner Sewing Factories directory (`factories_index`).
class FactoriesScreen extends ConsumerStatefulWidget {
  const FactoriesScreen({super.key});

  @override
  ConsumerState<FactoriesScreen> createState() => _FactoriesScreenState();
}

class _FactoriesScreenState extends ConsumerState<FactoriesScreen> {
  final _debouncer = AppDebouncer();
  String _search = '';

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  Future<void> _showFactoryForm({FactoryRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => FactoryFormPage(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(manufacturingRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<FactoryRecord>>(
      stream: repo.watchFactories(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل المصانع: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const LoadingView(message: 'جاري تحميل المصانع...');
        }
        final list = (snap.data ?? const [])
            .where((f) => ArabicNormalizer.containsNormalized(f.name, _search))
            .toList();

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => _showFactoryForm(),
          },
          child: SingleChildScrollView(
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  compact: true,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          onChanged: (v) => _debouncer.run(() => setState(() => _search = v)),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم المصنع...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PrimaryButton(
                            label: 'إضافة مصنع',
                            icon: Icons.add,
                            backgroundColor: colors.add,
                            onPressed: () => _showFactoryForm(),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'أدوات المصانع',
                            onSelected: (route) => context.go(route),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: '/factories/quantities',
                                child: ListTile(
                                  leading: Icon(Icons.inventory_2_outlined),
                                  title: Text('كميات الأصناف'),
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              PopupMenuItem(
                                value: '/factories/returns-all',
                                child: ListTile(
                                  leading: Icon(Icons.assignment_return_outlined),
                                  title: Text('مرتجعات الكل'),
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              PopupMenuItem(
                                value: '/factories/prices',
                                child: ListTile(
                                  leading: Icon(Icons.price_change_outlined),
                                  title: Text('أسعار الأصناف والخامات'),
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
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<FactoryRecord>(
                  items: list,
                  emptyIcon: Icons.factory_outlined,
                  emptyMessage: 'لا توجد مصانع مطابقة للبحث',
                  onRowTap: (f) => context.go('/factories/detail/${f.id}'),
                  mobileCardBuilder: (ctx, f) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        f.phone ?? 'بدون رقم هاتف',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'خيارات المصنع',
                        onSelected: (action) async {
                          if (action == 'open') {
                            ctx.go('/factories/detail/${f.id}');
                          } else if (action == 'edit') {
                            await _showFactoryForm(existing: f);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف مصنع',
                              message:
                                  'سيتم حذف المصنع (${f.name}) وكل سجل الخوارج والراجع والسلف الخاص به. متأكد؟',
                              isDanger: true,
                            );
                            if (ok) await repo.deleteFactory(f.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'open', child: Text('فتح حساب المصنع')),
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(label: '#', cellBuilder: (_, f) => Text('${f.id}')),
                    EnterpriseColumn(
                      label: 'اسم المصنع',
                      cellBuilder: (_, f) =>
                          Text(f.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(label: 'الهاتف', cellBuilder: (_, f) => Text(f.phone ?? '-')),
                    EnterpriseColumn(
                      label: 'إدارة الحساب',
                      cellBuilder: (ctx, f) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: () => ctx.go('/factories/detail/${f.id}'),
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: const Text('فتح الحساب'),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'المزيد',
                            onSelected: (action) async {
                              if (action == 'edit') {
                                await _showFactoryForm(existing: f);
                              } else if (action == 'delete') {
                                final ok = await showConfirmActionDialog(
                                  ctx,
                                  title: 'حذف مصنع',
                                  message:
                                      'سيتم حذف المصنع (${f.name}) وكل سجل الخوارج والراجع والسلف الخاص به. متأكد؟',
                                  isDanger: true,
                                );
                                if (ok) await repo.deleteFactory(f.id);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
                              PopupMenuItem(value: 'delete', child: Text('حذف المصنع')),
                            ],
                          ),
                        ],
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

/// Aggregated item quantities across all factories grouped by first word (`factory_quantities_all_items`).
class FactoryQuantitiesScreen extends ConsumerStatefulWidget {
  const FactoryQuantitiesScreen({super.key});

  @override
  ConsumerState<FactoryQuantitiesScreen> createState() => _FactoryQuantitiesScreenState();
}

class _FactoryQuantitiesScreenState extends ConsumerState<FactoryQuantitiesScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final b = AppFormatters.monthBounds(DateTime.now());
    _start = b.start;
    _end = b.end;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final repo = ref.watch(manufacturingRepositoryProvider);

    return FutureBuilder(
      future: repo.getAggregatedItemQuantities(start: _start, end: _end),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل الكميات: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (!snap.hasData) return const LoadingView();
        final rows = snap.data ?? const [];
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                            title: 'إجمالي كميات الأصناف (حسب النوع الأول)',
                            headers: const [
                              'الصنف الأساسي',
                              'إجمالي القطع',
                              'عدد المصانع',
                              'إجمالي القيمة',
                            ],
                            rows: rows
                                .map(
                                  (r) => [
                                    r.baseItem,
                                    '${r.totalQuantity}',
                                    '${r.factoryCount}',
                                    AppFormatters.formatNumber(r.totalValue),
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
                const SizedBox(height: 14),
                EnterpriseDataTable<
                  ({String baseItem, int totalQuantity, double totalValue, int factoryCount})
                >(
                  items: rows,
                  columns: [
                    EnterpriseColumn(
                      label: 'الموديل / الصنف الأساسي',
                      cellBuilder: (_, r) =>
                          Text(r.baseItem, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'إجمالي القطع المرتجعة',
                      numeric: true,
                      cellBuilder: (_, r) => Text('${r.totalQuantity} قطعة'),
                    ),
                    EnterpriseColumn(
                      label: 'عدد المصانع',
                      numeric: true,
                      cellBuilder: (_, r) => Text('${r.factoryCount}'),
                    ),
                    EnterpriseColumn(
                      label: 'إجمالي القيمة',
                      numeric: true,
                      cellBuilder: (_, r) => Text(AppFormatters.formatCurrency(r.totalValue)),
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

/// Cross-factory return totals summary (`factory_returns_all_factories`).
class AllFactoriesReturnsScreen extends ConsumerStatefulWidget {
  const AllFactoriesReturnsScreen({super.key});

  @override
  ConsumerState<AllFactoriesReturnsScreen> createState() => _AllFactoriesReturnsScreenState();
}

class _AllFactoriesReturnsScreenState extends ConsumerState<AllFactoriesReturnsScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final b = AppFormatters.monthBounds(DateTime.now());
    _start = b.start;
    _end = b.end;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final repo = ref.watch(manufacturingRepositoryProvider);

    return FutureBuilder(
      future: repo.getAllFactoriesReturnsSummary(start: _start, end: _end),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل المرتجعات: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (!snap.hasData) return const LoadingView();
        final rows = snap.data ?? const [];
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                            title: 'تقرير المرتجعات لجميع المصانع',
                            headers: const ['المصنع', 'إجمالي القطع', 'إجمالي القيمة'],
                            rows: rows
                                .map(
                                  (r) => [
                                    r.factory.name,
                                    '${r.totalPieces}',
                                    AppFormatters.formatNumber(r.totalValue),
                                  ],
                                )
                                .toList(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.print),
                      label: const Text('طباعة الكل PDF'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                EnterpriseDataTable<({FactoryRecord factory, int totalPieces, double totalValue})>(
                  items: rows,
                  onRowTap: (r) => context.go('/factories/detail/${r.factory.id}'),
                  columns: [
                    EnterpriseColumn(
                      label: 'المصنع',
                      cellBuilder: (_, r) =>
                          Text(r.factory.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'إجمالي القطع الراجعة',
                      numeric: true,
                      cellBuilder: (_, r) => Text('${r.totalPieces}'),
                    ),
                    EnterpriseColumn(
                      label: 'إجمالي القيمة',
                      numeric: true,
                      cellBuilder: (_, r) => Text(AppFormatters.formatCurrency(r.totalValue)),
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

/// Global sewing item prices & thread/elastic material prices (`factory_prices`, `thread_prices`, `elastic_prices`).
class FactoryPricesScreen extends ConsumerStatefulWidget {
  const FactoryPricesScreen({super.key});

  @override
  ConsumerState<FactoryPricesScreen> createState() => _FactoryPricesScreenState();
}

class _FactoryPricesScreenState extends ConsumerState<FactoryPricesScreen> {
  Future<Map<String, double>>? _pricesFuture;

  void _reloadPrices() {
    setState(() {
      _pricesFuture = ref.read(manufacturingRepositoryProvider).getGlobalMaterialPricesMap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(manufacturingRepositoryProvider);
    final colors = context.erpColors;
    _pricesFuture ??= repo.getGlobalMaterialPricesMap();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Material global prices card
          FutureBuilder<Map<String, double>>(
            future: _pricesFuture,
            builder: (context, snap) {
              final map = snap.data ?? const {};
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الأسعار العامة للخيوط والأستك',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: FactoryLedgerCalculator.materialKinds.entries.map((entry) {
                          final currentPrice = map[entry.key] ?? 0.0;
                          return ActionChip(
                            avatar: const Icon(Icons.sell_outlined, size: 18),
                            label: Text(
                              '${entry.value.label} (${entry.value.unit}): ${AppFormatters.formatCurrency(currentPrice)}',
                            ),
                            onPressed: () async {
                              final saved = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => MaterialPriceFormPage(
                                    itemKey: entry.key,
                                    label: entry.value.label,
                                    unit: entry.value.unit,
                                    initialPrice: currentPrice,
                                  ),
                                ),
                              );
                              if (saved == true && mounted) {
                                _reloadPrices();
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),

          // Global Item Prices Table
          StreamBuilder<List<FactoryItemPriceRecord>>(
            stream: repo.watchGlobalItemPrices(),
            builder: (context, snap) {
              final items = snap.data ?? const [];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            'قائمة الأسعار العامة للموديلات (${items.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          PrimaryButton(
                            label: 'إضافة سعر موديل',
                            icon: Icons.add,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => const GlobalItemPriceFormPage(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  EnterpriseDataTable<FactoryItemPriceRecord>(
                    items: items,
                    columns: [
                      EnterpriseColumn(
                        label: 'اسم الموديل / الكلمة الأولى',
                        cellBuilder: (_, i) =>
                            Text(i.itemName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      EnterpriseColumn(
                        label: 'سعر القطعة',
                        numeric: true,
                        cellBuilder: (_, i) => Text(AppFormatters.formatCurrency(i.pricePerUnit)),
                      ),
                      EnterpriseColumn(
                        label: 'آخر تحديث',
                        cellBuilder: (_, i) => Text(i.updatedAt),
                      ),
                      EnterpriseColumn(
                        label: 'حذف',
                        cellBuilder: (_, i) => IconButton(
                          icon: Icon(Icons.delete_outline, color: colors.danger),
                          onPressed: () => repo.deleteGlobalItemPrice(i.id),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
