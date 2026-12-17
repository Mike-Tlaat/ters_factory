import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'sales_forms.dart';

/// Standard Customer Invoices & Sacks/Dozens/Pieces Billing (`sold_products_index/add/edit/print`).
class RegularSalesScreen extends ConsumerStatefulWidget {
  const RegularSalesScreen({super.key});

  @override
  ConsumerState<RegularSalesScreen> createState() => _RegularSalesScreenState();
}

class _RegularSalesScreenState extends ConsumerState<RegularSalesScreen> {
  String _search = '';

  Future<void> _openInvoiceEditor({ClientInvoiceRecord? existing}) async {
    final repo = ref.read(inventorySalesRepositoryProvider);
    final products = await repo.getProducts();
    List<SoldProductRecord> initialLines = const [];
    if (existing != null) {
      final det = await repo.getClientInvoiceDetails(existing.id);
      initialLines = det.lines;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => ClientInvoiceFormPage(
          existing: existing,
          initialLines: initialLines,
          catalog: products,
        ),
      ),
    );
  }

  Future<void> _printInvoice(ClientInvoiceRecord inv) async {
    final det = await ref.read(inventorySalesRepositoryProvider).getClientInvoiceDetails(inv.id);
    if (!mounted) return;
    final fn = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: fn,
        title: 'فاتورة مبيعات رقم #${inv.id}',
        subtitle:
            'العميل: ${inv.clientName} • الهاتف: ${inv.clientPhone ?? "-"} • التاريخ: ${inv.saleDate}',
        summaryCards: [
          (
            label: 'إجمالي الأصناف',
            value: AppFormatters.formatCurrency(inv.totalAmount),
          ),
          (label: 'الخصم', value: AppFormatters.formatCurrency(inv.discountAmount)),
          (label: 'مبلغ إضافي', value: AppFormatters.formatCurrency(inv.additionalAmount)),
          (
            label: 'الإجمالي النهائي',
            value: AppFormatters.formatCurrency(inv.grandTotal),
          ),
        ],
        headers: const [
          'الصنف',
          'شكاير',
          'دست/شكارة',
          'قطع مفردة',
          'إجمالي القطع',
          'السعر',
          'الإجمالي',
        ],
        rows: det.lines
            .map(
              (l) => [
                l.productName,
                '${l.sacks}',
                '${l.sackDozens}',
                '${l.pieces}',
                '${l.quantity}',
                AppFormatters.formatNumber(l.unitPrice),
                AppFormatters.formatNumber(l.total),
              ],
            )
            .toList(),
      ),
    );
  }

  Future<void> _deleteWithPassword(ClientInvoiceRecord inv) async {
    final pass = await showPasswordVerifyDialog(
      context,
      title: 'حذف فاتورة #${inv.id}',
      message: 'أدخل كلمة مرور الفواتير لتأكيد حذف الفاتورة:',
    );
    if (pass == null) return;
    final valid = await ref.read(settingsRepositoryProvider).verifyInvoicePassword(pass);
    if (!valid) {
      if (mounted) {
        showAppToast(
          context,
          message: 'كلمة مرور الفواتير غير صحيحة',
          isError: true,
        );
      }
      return;
    }
    await ref.read(inventorySalesRepositoryProvider).deleteClientInvoice(inv.id);
    if (mounted) showAppToast(context, message: 'تم حذف الفاتورة بنجاح');
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<ClientInvoiceRecord>>(
      stream: repo.watchClientInvoices(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل الفواتير: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const LoadingView(message: 'جاري تحميل الفواتير...');
        }
        final list = (snap.data ?? const [])
            .where((inv) => ArabicNormalizer.containsNormalized(inv.clientName, _search))
            .toList();

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
                _openInvoiceEditor(),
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
                        width: 240,
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم العميل...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      PrimaryButton(
                        label: 'إنشاء فاتورة جديدة',
                        icon: Icons.add_shopping_cart_rounded,
                        backgroundColor: colors.add,
                        onPressed: () => _openInvoiceEditor(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<ClientInvoiceRecord>(
                  items: list,
                  emptyIcon: Icons.receipt_long_outlined,
                  emptyMessage: 'لا توجد فواتير مبيعات مطابقة',
                  onRowTap: (inv) => _printInvoice(inv),
                  mobileCardBuilder: (ctx, i) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '#${i.id} • ${i.clientName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        '${i.saleDate} • ${AppFormatters.formatCurrency(i.grandTotal)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: colors.save,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'print') {
                            _printInvoice(i);
                          } else if (action == 'edit') {
                            _openInvoiceEditor(existing: i);
                          } else if (action == 'delete') {
                            _deleteWithPassword(i);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'print', child: Text('طباعة PDF')),
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(label: 'رقم', cellBuilder: (_, i) => Text('#${i.id}')),
                    EnterpriseColumn(
                      label: 'العميل',
                      cellBuilder: (_, i) =>
                          Text(i.clientName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'التاريخ',
                      cellBuilder: (_, i) => Text(i.saleDate),
                    ),
                    EnterpriseColumn(
                      label: 'المجموع',
                      numeric: true,
                      cellBuilder: (_, i) => Text(AppFormatters.formatCurrency(i.totalAmount)),
                    ),
                    EnterpriseColumn(
                      label: 'خصم / إضافي',
                      numeric: true,
                      cellBuilder: (_, i) => Text(
                        '-${AppFormatters.formatNumber(i.discountAmount)} / +${AppFormatters.formatNumber(i.additionalAmount)}',
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'الصافي النهائي',
                      numeric: true,
                      cellBuilder: (_, i) => Text(
                        AppFormatters.formatCurrency(i.grandTotal),
                        style: TextStyle(color: colors.save, fontWeight: FontWeight.w800),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'إجراءات',
                      cellBuilder: (_, i) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'معاينة وطباعة PDF',
                            icon: const Icon(Icons.print_outlined),
                            onPressed: () => _printInvoice(i),
                          ),
                          IconButton(
                            tooltip: 'تعديل',
                            icon: Icon(Icons.edit_outlined, color: colors.edit),
                            onPressed: () => _openInvoiceEditor(existing: i),
                          ),
                          IconButton(
                            tooltip: 'حذف (محمي بكلمة مرور)',
                            icon: Icon(Icons.delete_outline, color: colors.danger),
                            onPressed: () => _deleteWithPassword(i),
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
