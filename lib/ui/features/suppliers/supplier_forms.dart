import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';

/// Standalone Add/Edit page for Suppliers.
class SupplierFormPage extends ConsumerStatefulWidget {
  const SupplierFormPage({super.key, this.existing});

  final SupplierRecord? existing;

  @override
  ConsumerState<SupplierFormPage> createState() => _SupplierFormPageState();
}

class _SupplierFormPageState extends ConsumerState<SupplierFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _phoneCtrl = TextEditingController(text: widget.existing?.phone ?? '');
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _nameFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(treasuryRepositoryProvider)
          .saveSupplier(
            id: widget.existing?.id,
            name: _nameCtrl.text,
            phone: _phoneCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ بيانات المورد');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ المورد: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل بيانات المورد' : 'إضافة مورد جديد',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات المورد'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم المورد *',
              hint: 'مثال: شركة النسيج الحديثة',
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              prefixIcon: Icons.local_shipping_outlined,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم المورد' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'رقم الهاتف',
              hint: '01xxxxxxxxx',
              controller: _phoneCtrl,
              focusNode: _phoneFocus,
              keyboardType: TextInputType.phone,
              prefixIcon: Icons.phone_outlined,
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

/// Standalone Add/Edit page for Supplier Advances.
class SupplierAdvanceFormPage extends ConsumerStatefulWidget {
  const SupplierAdvanceFormPage({
    super.key,
    required this.supplier,
    this.existing,
  });

  final SupplierRecord supplier;
  final SupplierChildAdvanceRecord? existing;

  @override
  ConsumerState<SupplierAdvanceFormPage> createState() => _SupplierAdvanceFormPageState();
}

class _SupplierAdvanceFormPageState extends ConsumerState<SupplierAdvanceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;

  late String _type;
  late String _repayMethod;
  late DateTime _pickedDt;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amountCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.amount) : '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _type = e?.type ?? 'deposit';
    _repayMethod = e?.repayMethod ?? 'daily';
    _pickedDt = AppFormatters.parseFlexibleDateTime(e?.date) ?? DateTime.now();
  }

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
      await ref
          .read(treasuryRepositoryProvider)
          .saveSupplierAdvance(
            id: widget.existing?.id,
            supplierId: widget.supplier.id,
            amount: amount,
            dateStr: AppFormatters.formatDateTime(_pickedDt),
            notes: _notesCtrl.text,
            type: _type,
            repayMethod: _repayMethod,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ حركة السلفة بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ السلفة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit
          ? 'تعديل سلفة: ${widget.supplier.name}'
          : 'حركة سلفة جديدة: ${widget.supplier.name}',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'تفاصيل حركة المورد'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'نوع الحركة'),
              items: const [
                DropdownMenuItem(
                  value: 'deposit',
                  child: Text('دفع للمورد (سلفة / إيداع)'),
                ),
                DropdownMenuItem(
                  value: 'withdrawal',
                  child: Text('سحب / استرداد من المورد'),
                ),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? 'deposit';
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _repayMethod,
              decoration: const InputDecoration(labelText: 'الربط بالخزينة اليومية'),
              items: const [
                DropdownMenuItem(
                  value: 'daily',
                  child: Text('ترحيل تلقائي للخزينة اليومية'),
                ),
                DropdownMenuItem(
                  value: 'advances_only',
                  child: Text('حساب السلف فقط (بدون خزينة)'),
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
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('التاريخ: ${AppFormatters.formatDateTime(_pickedDt)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _pickedDt,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null && mounted) {
                    setState(() {
                      _pickedDt = DateTime(
                        d.year,
                        d.month,
                        d.day,
                        _pickedDt.hour,
                        _pickedDt.minute,
                      );
                      _dirty = true;
                    });
                  }
                },
                child: const Text('تغيير'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone full page for viewing Supplier Account & Advances Ledger.
class SupplierLedgerPage extends ConsumerWidget {
  const SupplierLedgerPage({super.key, required this.supplier});

  final SupplierRecord supplier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(treasuryRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<SupplierChildAdvanceRecord>>(
      stream: repo.watchSupplierAdvances(supplier.id),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text('كشف حساب: ${supplier.name}')),
            body: ErrorView(message: 'تعذر تحميل كشف الحساب: ${snap.error}'),
          );
        }
        final rows = snap.data ?? const [];
        double dep = 0;
        double wd = 0;
        for (final r in rows) {
          if (r.type == 'withdrawal') {
            wd += r.amount;
          } else {
            dep += r.amount;
          }
        }
        final net = dep - wd;

        return Scaffold(
          appBar: AppBar(
            title: Text('كشف حساب المورد: ${supplier.name}'),
            actions: [
              IconButton(
                tooltip: 'طباعة الكشف PDF',
                icon: const Icon(Icons.print_rounded),
                onPressed: () async {
                  final fn =
                      ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
                  await PdfExportService.showPrintPreviewPage(
                    context,
                    report: PrintableReportData(
                      factoryName: fn,
                      title: 'كشف حساب المورد: ${supplier.name}',
                      summaryCards: [
                        (
                          label: 'إجمالي المدفوع له',
                          value: AppFormatters.formatCurrency(dep),
                        ),
                        (
                          label: 'إجمالي السحب/الرد',
                          value: AppFormatters.formatCurrency(wd),
                        ),
                        (
                          label: net >= 0 ? 'مستحقات لنا' : 'ديون علينا',
                          value: AppFormatters.formatCurrency(net.abs()),
                        ),
                      ],
                      headers: const [
                        '#',
                        'النوع',
                        'المبلغ',
                        'الخزينة',
                        'التاريخ',
                        'ملاحظات',
                      ],
                      rows: rows
                          .map(
                            (r) => [
                              '${r.advanceNumber}',
                              r.type == 'withdrawal' ? 'سحب/رد' : 'سلفة للمورد',
                              AppFormatters.formatNumber(r.amount),
                              r.repayMethod == 'daily' ? 'مربوط بالخزينة' : 'سلف فقط',
                              r.date,
                              r.notes ?? '-',
                            ],
                          )
                          .toList(),
                    ),
                  );
                },
              ),
            ],
          ),
          body: SafeArea(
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
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              net >= 0
                                  ? 'الصافي: لنا عند المورد ${AppFormatters.formatCurrency(net)}'
                                  : 'الصافي: علينا للمورد ${AppFormatters.formatCurrency(net.abs())}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: net >= 0 ? colors.save : colors.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'إيداعات: ${AppFormatters.formatCurrency(dep)} • سحوبات: ${AppFormatters.formatCurrency(wd)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        PrimaryButton(
                          label: 'سلفة / حركة جديدة',
                          icon: Icons.add,
                          backgroundColor: colors.add,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => SupplierAdvanceFormPage(supplier: supplier),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  EnterpriseDataTable<SupplierChildAdvanceRecord>(
                    items: rows,
                    emptyIcon: Icons.account_balance_wallet_outlined,
                    emptyMessage: 'لا توجد حركات مسجلة لهذا المورد',
                    mobileCardBuilder: (ctx, r) => AppCard(
                      compact: true,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${r.type == 'withdrawal' ? 'سحب / رد' : 'إيداع سلفة'} • ${AppFormatters.formatCurrency(r.amount)}',
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        subtitle: Text('${r.date} • ${r.notes ?? "-"}'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'edit') {
                              await Navigator.of(ctx).push(
                                MaterialPageRoute<bool>(
                                  builder: (_) => SupplierAdvanceFormPage(
                                    supplier: supplier,
                                    existing: r,
                                  ),
                                ),
                              );
                            } else if (action == 'delete') {
                              final ok = await showConfirmActionDialog(
                                ctx,
                                title: 'حذف حركة',
                                message:
                                    'حذف حركة السلفة #${r.advanceNumber} وإلغاء تأثيرها من الخزينة؟',
                                isDanger: true,
                              );
                              if (ok) await repo.deleteSupplierAdvance(r.id, supplier.id);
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
                        label: 'رقم',
                        cellBuilder: (_, r) => Text('${r.advanceNumber}'),
                      ),
                      EnterpriseColumn(
                        label: 'النوع',
                        cellBuilder: (_, r) => Chip(
                          label: Text(
                            r.type == 'withdrawal' ? 'سحب / رد' : 'إيداع سلفة',
                          ),
                          backgroundColor: (r.type == 'withdrawal' ? colors.save : colors.danger)
                              .withValues(alpha: 0.14),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'المبلغ',
                        numeric: true,
                        cellBuilder: (_, r) => Text(
                          AppFormatters.formatCurrency(r.amount),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'الربط بالخزينة',
                        cellBuilder: (_, r) => Text(
                          r.repayMethod == 'daily' ? 'مربوط بالخزينة' : 'سلف فقط',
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
                        label: 'إجراءات',
                        cellBuilder: (ctx, r) => PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'edit') {
                              await Navigator.of(ctx).push(
                                MaterialPageRoute<bool>(
                                  builder: (_) => SupplierAdvanceFormPage(
                                    supplier: supplier,
                                    existing: r,
                                  ),
                                ),
                              );
                            } else if (action == 'delete') {
                              final ok = await showConfirmActionDialog(
                                ctx,
                                title: 'حذف حركة',
                                message:
                                    'حذف حركة السلفة #${r.advanceNumber} وإلغاء تأثيرها من الخزينة؟',
                                isDanger: true,
                              );
                              if (ok) await repo.deleteSupplierAdvance(r.id, supplier.id);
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
          ),
        );
      },
    );
  }
}
