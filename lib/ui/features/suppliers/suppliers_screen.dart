import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';
import 'supplier_forms.dart';

/// Manages Suppliers directory and itemized Supplier Advances with treasury link & print statement.
class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSupplierForm({SupplierRecord? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SupplierFormPage(existing: existing),
      ),
    );
  }

  Future<void> _openSupplierLedger(SupplierRecord supplier) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupplierLedgerPage(supplier: supplier),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<SupplierRecord>>(
      stream: repo.watchSuppliers(),
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorView(
            message: 'تعذر تحميل الموردين: ${snap.error}',
            onRetry: () => setState(() {}),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const LoadingView(message: 'جاري تحميل الموردين...');
        }
        final list = (snap.data ?? const [])
            .where(
              (s) =>
                  ArabicNormalizer.containsNormalized(s.name, _search) ||
                  (s.phone != null && s.phone!.contains(_search)),
            )
            .toList();

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
                _showSupplierForm(),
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
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم المورد أو رقم الهاتف...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      PrimaryButton(
                        label: 'إضافة مورد جديد',
                        icon: Icons.add,
                        backgroundColor: colors.add,
                        onPressed: () => _showSupplierForm(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                EnterpriseDataTable<SupplierRecord>(
                  items: list,
                  emptyIcon: Icons.local_shipping_outlined,
                  emptyMessage: 'لا يوجد موردون مطابقون للبحث',
                  onRowTap: _openSupplierLedger,
                  mobileCardBuilder: (ctx, s) => AppCard(
                    compact: true,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        s.phone ?? 'بدون رقم هاتف',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'خيارات المورد',
                        onSelected: (action) async {
                          if (action == 'ledger') {
                            await _openSupplierLedger(s);
                          } else if (action == 'edit') {
                            await _showSupplierForm(existing: s);
                          } else if (action == 'delete') {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف مورد',
                              message: 'سيتم حذف المورد (${s.name}) وسلفه المرتبطة. متأكد؟',
                              isDanger: true,
                            );
                            if (ok) await repo.deleteSupplier(s.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'ledger',
                            child: Text('كشف السلف والحساب'),
                          ),
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  ),
                  columns: [
                    EnterpriseColumn(label: 'الكود', cellBuilder: (_, s) => Text('#${s.id}')),
                    EnterpriseColumn(
                      label: 'اسم المورد',
                      cellBuilder: (_, s) =>
                          Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    EnterpriseColumn(
                      label: 'الهاتف',
                      cellBuilder: (_, s) => Text(s.phone ?? '-'),
                    ),
                    EnterpriseColumn(
                      label: 'إجراءات',
                      cellBuilder: (ctx, s) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: () => _openSupplierLedger(s),
                            icon: const Icon(Icons.account_balance_wallet_outlined, size: 17),
                            label: const Text('كشف الحساب'),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'المزيد',
                            onSelected: (action) async {
                              if (action == 'edit') {
                                await _showSupplierForm(existing: s);
                              } else if (action == 'delete') {
                                final ok = await showConfirmActionDialog(
                                  ctx,
                                  title: 'حذف مورد',
                                  message: 'سيتم حذف المورد (${s.name}) وسلفه المرتبطة. متأكد؟',
                                  isDanger: true,
                                );
                                if (ok) await repo.deleteSupplier(s.id);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('تعديل البيانات'),
                              ),
                              PopupMenuItem(value: 'delete', child: Text('حذف المورد')),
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
