import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'special_invoice_editor_page.dart';
import 'sales_forms.dart';

class SpecialClientInvoicesScreen extends ConsumerWidget {
  const SpecialClientInvoicesScreen({super.key, required this.clientId});

  final int clientId;

  Future<void> _printInvoice(BuildContext context, WidgetRef ref, int invoiceId) async {
    final repository = ref.read(inventorySalesRepositoryProvider);
    final details = await repository.getSpecialInvoiceDetails(invoiceId);
    if (!context.mounted) return;
    final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: factoryName,
        title: 'فاتورة مبيعات خاصة #${details.invoice.id}',
        subtitle: 'العميل: ${details.client.name} | التاريخ: ${details.invoice.saleDate}',
        summaryCards: [
          (label: 'الإجمالي الصافي للفاتورة الخاصة', value: AppFormatters.formatCurrency(details.invoice.grandTotal)),
        ],
        headers: const ['الصنف', 'شكاير', 'دست/شكارة', 'قطع مفردة', 'سعر القطعة', 'إجمالي الصنف'],
        rows: details.lines
            .map((line) => [
              line.productName,
              '${line.sacks}',
              '${line.sackDozens}',
              '${line.pieces}',
              AppFormatters.formatNumber(line.unitPrice),
              AppFormatters.formatNumber(line.total),
            ])
            .toList(),
      ),
    );
  }

  Future<void> _editInvoice(
    BuildContext context,
    SpecialInvoiceRecord invoice,
    SpecialClientRecord client,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialInvoiceEditorPage(
          clients: [client],
          existingInvoiceId: invoice.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(inventorySalesRepositoryProvider);
    return FutureBuilder<SpecialClientRecord?>(
      future: repository.getSpecialClient(clientId),
      builder: (context, clientSnapshot) {
        if (clientSnapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('فواتير العميل')),
            body: ErrorView(message: 'تعذر تحميل بيانات العميل: ${clientSnapshot.error}'),
          );
        }
        if (!clientSnapshot.hasData) return const Center(child: CircularProgressIndicator());
        final client = clientSnapshot.data;
        if (client == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('فواتير العميل')),
            body: const Center(child: Text('العميل غير موجود.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text('فواتير العميل: ${client.name}'),
            actions: [
              IconButton(
                tooltip: 'كشف الحساب',
                icon: const Icon(Icons.account_balance_wallet_outlined),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => ClientAccountLedgerPage(client: client)),
                ),
              ),
            ],
          ),
          body: StreamBuilder<List<SpecialInvoiceRecord>>(
            stream: repository.watchSpecialInvoices(clientId: client.id),
            builder: (context, invoiceSnapshot) {
              if (invoiceSnapshot.hasError) {
                return ErrorView(message: 'تعذر تحميل فواتير العميل: ${invoiceSnapshot.error}');
              }
              final invoices = invoiceSnapshot.data ?? const [];
              return SingleChildScrollView(
                padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push<bool>(
                            MaterialPageRoute<bool>(
                              builder: (_) => SpecialInvoiceEditorPage(clients: [client]),
                            ),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('فاتورة خاصة جديدة'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(builder: (_) => ClientAccountLedgerPage(client: client)),
                          ),
                          icon: const Icon(Icons.account_balance_wallet_outlined),
                          label: const Text('كشف الحساب'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    EnterpriseDataTable<SpecialInvoiceRecord>(
                      items: invoices,
                      emptyIcon: Icons.receipt_long_outlined,
                      emptyMessage: 'لا توجد فواتير خاصة مسجلة لهذا العميل.',
                      onRowTap: (invoice) => _printInvoice(context, ref, invoice.id),
                      mobileCardBuilder: (ctx, invoice) => ListTile(
                        title: Text('فاتورة #${invoice.id}'),
                        subtitle: Text(
                          '${invoice.saleDate} • ${AppFormatters.formatCurrency(invoice.grandTotal)}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'print') {
                              await _printInvoice(ctx, ref, invoice.id);
                            } else if (action == 'edit') {
                              await _editInvoice(ctx, invoice, client);
                            } else if (action == 'delete') {
                              await _deleteInvoice(ctx, repository, invoice);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'print', child: Text('معاينة وطباعة')),
                            PopupMenuItem(value: 'edit', child: Text('تعديل الفاتورة')),
                            PopupMenuItem(value: 'delete', child: Text('حذف الفاتورة')),
                          ],
                        ),
                      ),
                      columns: [
                        EnterpriseColumn(label: 'رقم الفاتورة', cellBuilder: (_, invoice) => Text('#${invoice.id}')),
                        EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, invoice) => Text(invoice.saleDate)),
                        EnterpriseColumn(
                          label: 'الصافي',
                          numeric: true,
                          cellBuilder: (_, invoice) => Text(AppFormatters.formatCurrency(invoice.grandTotal)),
                        ),
                        EnterpriseColumn(
                          label: 'معاينة وطباعة',
                          cellBuilder: (ctx, invoice) => IconButton(
                            tooltip: 'معاينة وطباعة',
                            icon: const Icon(Icons.print_outlined),
                            onPressed: () => _printInvoice(ctx, ref, invoice.id),
                          ),
                        ),
                        EnterpriseColumn(
                          label: 'إجراءات',
                          cellBuilder: (ctx, invoice) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'تعديل الفاتورة',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _editInvoice(ctx, invoice, client),
                              ),
                              IconButton(
                                tooltip: 'حذف الفاتورة',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteInvoice(ctx, repository, invoice),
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
          ),
        );
      },
    );
  }

  Future<void> _deleteInvoice(
    BuildContext context,
    InventorySalesRepository repository,
    SpecialInvoiceRecord invoice,
  ) async {
    final confirmed = await showConfirmActionDialog(
      context,
      title: 'حذف فاتورة خاصة',
      message: 'سيتم حذف الفاتورة وإزالة قيد المديونية المرتبط بها من حساب العميل.',
      isDanger: true,
    );
    if (confirmed) await repository.deleteSpecialInvoice(invoice.id);
  }
}
