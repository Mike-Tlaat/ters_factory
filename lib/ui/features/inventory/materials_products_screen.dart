import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'inventory_forms.dart';

/// Raw Materials inventory management (`raw_materials_index/add/edit/print`).
class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  String _search = '';

  Future<void> _showForm({RawMaterialRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => RawMaterialFormPage(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<RawMaterialRecord>>(
      stream: repo.watchRawMaterials(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل الخامات: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const LoadingView(message: 'جاري تحميل الخامات...');
        }
        final list = (snap.data ?? const [])
            .where((m) => ArabicNormalizer.containsNormalized(m.name, _search))
            .toList();

        return StateViewSwitcher(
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
                        width: 240,
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم الخامة...',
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
                            label: 'إضافة خامة',
                            icon: Icons.add,
                            backgroundColor: colors.add,
                            onPressed: () => _showForm(),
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
                                  title: 'جرد مخزن الخامات',
                                  headers: const ['الخامة', 'الكمية', 'الوحدة', 'المورد'],
                                  rows: list
                                      .map(
                                        (m) => [
                                          m.name,
                                          AppFormatters.formatNumber(m.quantity),
                                          m.unit,
                                          m.supplierName ?? '-',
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
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<RawMaterialRecord>(
                  items: list,
                  emptyIcon: Icons.inventory_2_outlined,
                  emptyMessage: 'لا توجد خامات مطابقة للبحث',
                  mobileCardBuilder: (ctx, m) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.name, style: Theme.of(ctx).textTheme.titleSmall),
                      subtitle: Text(
                        '${AppFormatters.formatNumber(m.quantity)} ${m.unit}${m.supplierName != null ? " • ${m.supplierName}" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await _showForm(existing: m);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف خامة',
                              message: 'حذف (${m.name}) من المخزن؟',
                              isDanger: true,
                            );
                            if (ok) {
                              await repo.deleteRawMaterial(m.id);
                              if (ctx.mounted) {
                                showAppToast(
                                  ctx,
                                  message: 'تم حذف الخامة (${m.name})',
                                  actionLabel: 'تراجع',
                                  onAction: () => repo.saveRawMaterial(
                                    name: m.name,
                                    quantity: m.quantity,
                                    unit: m.unit,
                                    supplierName: m.supplierName,
                                  ),
                                );
                              }
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(
                      label: 'اسم الخامة',
                      cellBuilder: (_, m) =>
                          Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'الكمية',
                      numeric: true,
                      cellBuilder: (_, m) => Text(AppFormatters.formatNumber(m.quantity)),
                    ),
                    EnterpriseColumn(label: 'الوحدة', cellBuilder: (_, m) => Text(m.unit)),
                    EnterpriseColumn(
                      label: 'المورد',
                      cellBuilder: (_, m) => Text(m.supplierName ?? '-'),
                    ),
                    EnterpriseColumn(
                      label: 'إجراءات',
                      cellBuilder: (ctx, m) => PopupMenuButton<String>(
                        tooltip: 'خيارات',
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await _showForm(existing: m);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف خامة',
                              message: 'حذف (${m.name}) من المخزن؟',
                              isDanger: true,
                            );
                            if (ok) {
                              await repo.deleteRawMaterial(m.id);
                              if (ctx.mounted) {
                                showAppToast(
                                  ctx,
                                  message: 'تم حذف الخامة (${m.name})',
                                  actionLabel: 'تراجع',
                                  onAction: () => repo.saveRawMaterial(
                                    name: m.name,
                                    quantity: m.quantity,
                                    unit: m.unit,
                                    supplierName: m.supplierName,
                                  ),
                                );
                              }
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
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

/// Finished Products Catalog (`products_index/add/edit`).
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _search = '';

  Future<void> _showProductForm({ProductRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => ProductFormPage(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<ProductRecord>>(
      stream: repo.watchProducts(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل المنتجات: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const LoadingView(message: 'جاري تحميل المنتجات...');
        }
        final list = (snap.data ?? const [])
            .where(
              (p) =>
                  ArabicNormalizer.containsNormalized(p.name, _search) ||
                  (p.productCode ?? '').toLowerCase().contains(_search.toLowerCase()),
            )
            .toList();

        return StateViewSwitcher(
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
                        width: 240,
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم أو كود المنتج...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      PrimaryButton(
                        label: 'إضافة منتج',
                        icon: Icons.add,
                        backgroundColor: colors.add,
                        onPressed: () => _showProductForm(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<ProductRecord>(
                  items: list,
                  emptyIcon: Icons.checkroom_outlined,
                  emptyMessage: 'لا توجد منتجات مطابقة للبحث',
                  mobileCardBuilder: (ctx, p) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(p.name, style: Theme.of(ctx).textTheme.titleSmall),
                      subtitle: Text(
                        '${p.productCode != null ? "الكود: ${p.productCode} • " : ""}المخزن: ${p.quantity} قطعة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await _showProductForm(existing: p);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف منتج',
                              message: 'حذف (${p.name}) من قائمة المنتجات النشطة؟',
                              isDanger: true,
                            );
                            if (ok) {
                              await repo.softDeleteProduct(p.id);
                              if (ctx.mounted) {
                                showAppToast(
                                  ctx,
                                  message: 'تمت أرشفة المنتج (${p.name})',
                                  actionLabel: 'تراجع',
                                  onAction: () => repo.restoreProduct(p.id),
                                );
                              }
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(
                      label: 'الكود',
                      cellBuilder: (_, p) => Text(p.productCode ?? '-'),
                    ),
                    EnterpriseColumn(
                      label: 'اسم المنتج',
                      cellBuilder: (_, p) =>
                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'الكمية بالمخزن',
                      numeric: true,
                      cellBuilder: (_, p) => Chip(
                        label: Text('${p.quantity}'),
                        backgroundColor: (p.quantity <= 10 ? colors.danger : colors.save)
                            .withValues(alpha: 0.14),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'إجراءات',
                      cellBuilder: (ctx, p) => PopupMenuButton<String>(
                        tooltip: 'خيارات',
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await _showProductForm(existing: p);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف منتج',
                              message: 'حذف (${p.name}) من قائمة المنتجات النشطة؟',
                              isDanger: true,
                            );
                            if (ok) {
                              await repo.softDeleteProduct(p.id);
                              if (ctx.mounted) {
                                showAppToast(
                                  ctx,
                                  message: 'تمت أرشفة المنتج (${p.name})',
                                  actionLabel: 'تراجع',
                                  onAction: () => repo.restoreProduct(p.id),
                                );
                              }
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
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
