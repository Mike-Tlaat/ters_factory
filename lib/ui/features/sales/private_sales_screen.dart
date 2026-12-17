import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'sales_forms.dart';
import 'special_invoice_editor_page.dart';
import 'special_client_invoices_screen.dart';

/// Private / VIP Wholesale Clients, Custom Prices, Special Invoices & Client Account Ledgers.
class PrivateSalesScreen extends ConsumerStatefulWidget {
  const PrivateSalesScreen({super.key});

  @override
  ConsumerState<PrivateSalesScreen> createState() => _PrivateSalesScreenState();
}

class _PrivateSalesScreenState extends ConsumerState<PrivateSalesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _showClientForm({SpecialClientRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialClientFormPage(existing: existing),
      ),
    );
  }

  Future<void> _openClientAccountLedger(SpecialClientRecord client) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClientAccountLedgerPage(client: client),
      ),
    );
  }

  Future<void> _openClientInvoices(SpecialClientRecord client) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SpecialClientInvoicesScreen(clientId: client.id),
      ),
    );
  }

  Future<void> _openCreateSpecialInvoice(List<SpecialClientRecord> clients) async {
    if (clients.isEmpty) {
      showAppToast(context, message: 'أضف عميلاً خاصاً أولاً', isError: true);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialInvoiceEditorPage(clients: clients),
      ),
    );
  }

  Future<void> _openEditSpecialInvoice(
    SpecialInvoiceRecord invoice,
    List<SpecialClientRecord> clients,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialInvoiceEditorPage(
          clients: clients,
          existingInvoiceId: invoice.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<SpecialClientRecord>>(
      stream: repo.watchSpecialClients(),
      builder: (context, clientSnap) {
        if (clientSnap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل العملاء الخاصين: ${clientSnap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (clientSnap.connectionState == ConnectionState.waiting && !clientSnap.hasData) {
          return const LoadingView(message: 'جاري تحميل العملاء...');
        }
        final clients = clientSnap.data ?? const [];
        final clientMap = {for (final c in clients) c.id: c.name};

        return Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: TabBar(
                controller: _tabCtrl,
                tabs: const [
                  Tab(
                    icon: Icon(Icons.account_balance_wallet),
                    text: 'العملاء وكشف الحساب',
                  ),
                  Tab(
                    icon: Icon(Icons.price_change),
                    text: 'أسعار العملاء الخاصة',
                  ),
                  Tab(icon: Icon(Icons.receipt_long), text: 'الفواتير الخاصة'),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  // Tab 1: Clients & Account Ledgers
                  SingleChildScrollView(
                    padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: PrimaryButton(
                            label: 'إضافة عميل حساب خاص',
                            icon: Icons.person_add,
                            backgroundColor: colors.add,
                            onPressed: () => _showClientForm(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        EnterpriseDataTable<SpecialClientRecord>(
                          items: clients,
                          emptyIcon: Icons.star_outline_rounded,
                          emptyMessage: 'لا يوجد عملاء خاصون مسجلون',
                          onRowTap: _openClientInvoices,
                          mobileCardBuilder: (ctx, c) => AppCard(
                            compact: true,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(c.name, style: Theme.of(ctx).textTheme.titleSmall),
                              subtitle: Text(c.phone ?? 'بدون هاتف'),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'ledger') {
                                    _openClientAccountLedger(c);
                                  } else if (action == 'invoices') {
                                    _openClientInvoices(c);
                                  } else if (action == 'edit') {
                                    _showClientForm(existing: c);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'invoices',
                                    child: Text('فواتير العميل'),
                                  ),
                                  PopupMenuItem(
                                    value: 'ledger',
                                    child: Text('كشف الحساب والدفعات'),
                                  ),
                                  PopupMenuItem(value: 'edit', child: Text('تعديل')),
                                ],
                              ),
                            ),
                          ),
                          columns: [
                            EnterpriseColumn(
                              label: 'اسم العميل',
                              cellBuilder: (_, c) =>
                                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            EnterpriseColumn(
                              label: 'الهاتف',
                              cellBuilder: (_, c) => Text(c.phone ?? '-'),
                            ),
                            EnterpriseColumn(
                              label: 'إدارة',
                              cellBuilder: (_, c) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _openClientInvoices(c),
                                    icon: const Icon(Icons.receipt_long, size: 17),
                                    label: const Text('فواتير العميل'),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _openClientAccountLedger(c),
                                    icon: const Icon(Icons.account_balance, size: 17),
                                    label: const Text('كشف الحساب'),
                                  ),
                                  IconButton(
                                    tooltip: 'تعديل',
                                    icon: Icon(Icons.edit_outlined, color: colors.edit),
                                    onPressed: () => _showClientForm(existing: c),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Tab 2: Client Price Catalogs
                  _SpecialPricesTab(clients: clients),

                  // Tab 3: Special Invoices
                  StreamBuilder<List<SpecialInvoiceRecord>>(
                    stream: repo.watchSpecialInvoices(),
                    builder: (context, invSnap) {
                      final invs = invSnap.data ?? const [];
                      return SingleChildScrollView(
                        padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: PrimaryButton(
                                label: 'فاتورة مبيعات خاصة جديدة',
                                icon: Icons.add,
                                backgroundColor: colors.add,
                                onPressed: () => _openCreateSpecialInvoice(clients),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            EnterpriseDataTable<SpecialInvoiceRecord>(
                              items: invs,
                              emptyIcon: Icons.receipt_long_outlined,
                              emptyMessage: 'لا توجد فواتير خاصة بعد',
                              mobileCardBuilder: (ctx, i) => AppCard(
                                compact: true,
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '#${i.id} • ${clientMap[i.clientId] ?? "-"}',
                                    style: Theme.of(ctx).textTheme.titleSmall,
                                  ),
                                  subtitle: Text(
                                    '${i.saleDate} • ${AppFormatters.formatCurrency(i.grandTotal)}',
                                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                      color: colors.save,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        await _openEditSpecialInvoice(i, clients);
                                      } else if (action == 'delete') {
                                        final ok = await showConfirmActionDialog(
                                          ctx,
                                          title: 'حذف فاتورة خاصة',
                                          message:
                                              'سيتم حذف الفاتورة وإزالة قيد المديونية المرتبط بها من حساب العميل.',
                                          isDanger: true,
                                        );
                                        if (ok) await repo.deleteSpecialInvoice(i.id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'edit', child: Text('تعديل الفاتورة')),
                                      PopupMenuItem(value: 'delete', child: Text('حذف الفاتورة')),
                                    ],
                                  ),
                                ),
                              ),
                              columns: [
                                EnterpriseColumn(
                                  label: 'رقم',
                                  cellBuilder: (_, i) => Text('#${i.id}'),
                                ),
                                EnterpriseColumn(
                                  label: 'العميل',
                                  cellBuilder: (_, i) => Text(
                                    clientMap[i.clientId] ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                EnterpriseColumn(
                                  label: 'التاريخ',
                                  cellBuilder: (_, i) => Text(i.saleDate),
                                ),
                                EnterpriseColumn(
                                  label: 'الصافي',
                                  numeric: true,
                                  cellBuilder: (_, i) => Text(
                                    AppFormatters.formatCurrency(i.grandTotal),
                                    style: TextStyle(
                                      color: colors.save,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                EnterpriseColumn(
                                  label: 'إجراءات',
                                  cellBuilder: (ctx, i) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'تعديل الفاتورة',
                                        icon: Icon(Icons.edit_outlined, color: colors.edit),
                                        onPressed: () => _openEditSpecialInvoice(i, clients),
                                      ),
                                      IconButton(
                                        tooltip: 'حذف الفاتورة',
                                        icon: Icon(Icons.delete_outline, color: colors.danger),
                                        onPressed: () async {
                                          final ok = await showConfirmActionDialog(
                                            ctx,
                                            title: 'حذف فاتورة خاصة',
                                            message:
                                                'سيتم حذف الفاتورة وإزالة قيد المديونية المرتبط بها من حساب العميل.',
                                            isDanger: true,
                                          );
                                          if (ok) await repo.deleteSpecialInvoice(i.id);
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
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpecialPricesTab extends ConsumerStatefulWidget {
  const _SpecialPricesTab({required this.clients});
  final List<SpecialClientRecord> clients;

  @override
  ConsumerState<_SpecialPricesTab> createState() => _SpecialPricesTabState();
}

class _SpecialPricesTabState extends ConsumerState<_SpecialPricesTab> {
  int? _clientId;

  @override
  Widget build(BuildContext context) {
    if (widget.clients.isEmpty) {
      return const Center(
        child: Text('أضف عميلاً خاصاً أولاً لتحديد أسعاره'),
      );
    }
    final activeId = widget.clients.any((c) => c.id == _clientId)
        ? _clientId!
        : widget.clients.first.id;
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<SpecialClientPriceRecord>>(
      stream: repo.watchSpecialClientPrices(activeId),
      builder: (context, snap) {
        final prices = snap.data ?? const [];
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: DropdownButtonFormField<int>(
                      initialValue: activeId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'اختر العميل'),
                      items: widget.clients
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _clientId = v),
                    ),
                  ),
                  PrimaryButton(
                    label: 'إضافة تسعيرة',
                    icon: Icons.add,
                    backgroundColor: colors.add,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (_) => SpecialPriceFormPage(clientId: activeId),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              EnterpriseDataTable<SpecialClientPriceRecord>(
                items: prices,
                columns: [
                  EnterpriseColumn(
                    label: 'الكود',
                    cellBuilder: (_, p) => Text(p.productCode ?? '-'),
                  ),
                  EnterpriseColumn(
                    label: 'اسم الصنف',
                    cellBuilder: (_, p) => Text(p.itemName),
                  ),
                  EnterpriseColumn(
                    label: 'سعر القطعة',
                    numeric: true,
                    cellBuilder: (_, p) => Text(AppFormatters.formatCurrency(p.pricePerUnit)),
                  ),
                  EnterpriseColumn(
                    label: 'حذف',
                    cellBuilder: (_, p) => IconButton(
                      icon: Icon(Icons.delete_outline, color: colors.danger),
                      onPressed: () => repo.deleteSpecialClientPrice(p.id),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
