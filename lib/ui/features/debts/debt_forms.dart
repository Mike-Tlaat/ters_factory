import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';

/// Standalone Add page for Factory/Supplier Debt & Receivable movements.
class DebtMovementFormPage extends ConsumerStatefulWidget {
  const DebtMovementFormPage({super.key, required this.entity});

  final UnifiedDebtEntity entity;

  @override
  ConsumerState<DebtMovementFormPage> createState() => _DebtMovementFormPageState();
}

class _DebtMovementFormPageState extends ConsumerState<DebtMovementFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _type = 'withdrawal';
  String _repayMethod = 'daily';
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _amountFocus.dispose();
    _notesFocus.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _amountFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      final repo = ref.read(treasuryRepositoryProvider);
      final nowStr = AppFormatters.formatDateTime(DateTime.now());
      if (widget.entity.entityType == 'factory') {
        await repo.addFactoryCashAdvance(
          factoryId: widget.entity.entityId,
          amount: amount,
          dateStr: nowStr,
          notes: _notesCtrl.text,
          type: _type,
          repayMethod: _repayMethod,
        );
      } else {
        await repo.saveSupplierAdvance(
          supplierId: widget.entity.entityId,
          amount: amount,
          dateStr: nowStr,
          notes: _notesCtrl.text,
          type: _type,
          repayMethod: _repayMethod,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تسجيل الحركة بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الحركة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'حركة جديدة: ${widget.entity.name}',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الحركة المالية'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'نوع الحركة'),
              items: const [
                DropdownMenuItem(
                  value: 'deposit',
                  child: Text('سلفة جديدة / دفع لهم (لنا)'),
                ),
                DropdownMenuItem(
                  value: 'withdrawal',
                  child: Text('سداد / استرداد نقدي'),
                ),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? 'withdrawal';
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _repayMethod,
              decoration: const InputDecoration(labelText: 'تأثير الخزينة'),
              items: const [
                DropdownMenuItem(
                  value: 'daily',
                  child: Text('ربط بالخزينة اليومية'),
                ),
                DropdownMenuItem(
                  value: 'advances_only',
                  child: Text('سلف فقط (دفتري)'),
                ),
              ],
              onChanged: (v) => setState(() {
                _repayMethod = v ?? 'daily';
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'المبلغ *',
              hint: '0.00',
              controller: _amountCtrl,
              focusNode: _amountFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              validator: (v) {
                final amt = AppFormatters.parseNumber(v ?? '');
                if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'ملاحظات',
              hint: 'بيان اختياري...',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone detail page viewing movements for a Factory or Supplier debt account.
class DebtDetailPage extends ConsumerStatefulWidget {
  const DebtDetailPage({super.key, required this.entity});

  final UnifiedDebtEntity entity;

  @override
  ConsumerState<DebtDetailPage> createState() => _DebtDetailPageState();
}

class _DebtDetailPageState extends ConsumerState<DebtDetailPage> {
  Future<void> _addMovement() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DebtMovementFormPage(entity: widget.entity),
      ),
    );
    if (changed == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;
    final entityLabel = widget.entity.entityType == 'factory' ? 'المصنع' : 'المورد';

    return Scaffold(
      appBar: AppBar(title: Text('حركات $entityLabel: ${widget.entity.name}')),
      body: SafeArea(
        child: FutureBuilder<List<DebtMovementRow>>(
          future: repo.getDebtMovements(
            entityType: widget.entity.entityType,
            entityId: widget.entity.entityId,
          ),
          builder: (context, snap) {
            if (snap.hasError) {
              return ErrorView(
                message: 'تعذر تحميل الحركات: ${snap.error}',
                onRetry: () => setState(() {}),
              );
            }
            if (!snap.hasData) return const LoadingView();
            final rows = snap.data!;

            return SingleChildScrollView(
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
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.entity.balance >= 0
                                  ? 'مستحق لنا: ${AppFormatters.formatCurrency(widget.entity.balance)}'
                                  : 'دين علينا: ${AppFormatters.formatCurrency(widget.entity.balance.abs())}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: widget.entity.balance >= 0 ? colors.save : colors.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'إجمالي الحركات: ${rows.length}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        PrimaryButton(
                          label: 'إضافة حركة',
                          icon: Icons.add,
                          backgroundColor: colors.add,
                          onPressed: _addMovement,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  EnterpriseDataTable<DebtMovementRow>(
                    items: rows,
                    emptyIcon: Icons.receipt_long_outlined,
                    emptyMessage: 'لا توجد حركات مسجلة لهذه الجهة',
                    mobileCardBuilder: (ctx, r) => AppCard(
                      compact: true,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${r.type == 'withdrawal' ? 'سداد / سحب' : 'إيداع سلفة'} • ${AppFormatters.formatCurrency(r.amount)}',
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        subtitle: Text('${r.date} • ${r.notes ?? "-"}'),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline, color: colors.danger),
                          onPressed: () async {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف حركة',
                              message: 'حذف هذه الحركة مع إزالة أثرها من الخزينة؟',
                              isDanger: true,
                            );
                            if (ok) {
                              if (widget.entity.entityType == 'factory') {
                                await repo.deleteFactoryCashAdvance(r.id);
                              } else {
                                await repo.deleteSupplierAdvance(r.id, widget.entity.entityId);
                              }
                              if (mounted) setState(() {});
                            }
                          },
                        ),
                      ),
                    ),
                    columns: [
                      EnterpriseColumn(
                        label: 'النوع',
                        cellBuilder: (_, r) => Text(
                          r.type == 'withdrawal' ? 'سداد / سحب' : 'إيداع سلفة',
                          style: TextStyle(
                            color: r.type == 'withdrawal' ? colors.save : colors.danger,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'المبلغ',
                        numeric: true,
                        cellBuilder: (_, r) => Text(AppFormatters.formatCurrency(r.amount)),
                      ),
                      EnterpriseColumn(
                        label: 'الخزينة',
                        cellBuilder: (_, r) => Text(
                          r.repayMethod == 'daily' ? 'خزينة يومية' : 'سلف فقط',
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'التاريخ',
                        cellBuilder: (_, r) => Text(r.date),
                      ),
                      EnterpriseColumn(
                        label: 'ملاحظات',
                        cellBuilder: (_, r) => Text(r.notes ?? '-'),
                      ),
                      EnterpriseColumn(
                        label: 'حذف',
                        cellBuilder: (ctx, r) => IconButton(
                          icon: Icon(Icons.delete_outline, color: colors.danger),
                          onPressed: () async {
                            final ok = await showConfirmActionDialog(
                              ctx,
                              title: 'حذف حركة',
                              message: 'حذف هذه الحركة مع إزالة أثرها من الخزينة؟',
                              isDanger: true,
                            );
                            if (ok) {
                              if (widget.entity.entityType == 'factory') {
                                await repo.deleteFactoryCashAdvance(r.id);
                              } else {
                                await repo.deleteSupplierAdvance(r.id, widget.entity.entityId);
                              }
                              if (mounted) setState(() {});
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
