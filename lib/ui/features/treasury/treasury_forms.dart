import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/factory_ledger_calculator.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';

/// Standalone Add/Edit page for Daily Expenses & Cash Wallet Notes.
class ExpenseFormPage extends ConsumerStatefulWidget {
  const ExpenseFormPage({
    super.key,
    this.existing,
    required this.isCashWallet,
  });

  final DailyExpenseRecord? existing;
  final bool isCashWallet;

  @override
  ConsumerState<ExpenseFormPage> createState() => _ExpenseFormPageState();
}

class _ExpenseFormPageState extends ConsumerState<ExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _descFocus = FocusNode();
  final _amountFocus = FocusNode();
  late final TextEditingController _descCtrl;
  late final TextEditingController _amountCtrl;
  late DateTime _pickedDt;

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _descCtrl = TextEditingController(
      text: e == null
          ? ''
          : (widget.isCashWallet
                ? FactoryLedgerCalculator.stripCashWalletPrefix(e.description)
                : e.description),
    );
    _amountCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.amount) : '',
    );
    _pickedDt = AppFormatters.parseFlexibleDateTime(e?.date) ?? DateTime.now();
  }

  @override
  void dispose() {
    _descFocus.dispose();
    _amountFocus.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_descCtrl.text.trim().isEmpty) {
        _descFocus.requestFocus();
      } else {
        _amountFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      final repo = ref.read(treasuryRepositoryProvider);
      final dtStr = AppFormatters.formatDateTime(_pickedDt);
      if (widget.existing == null) {
        await repo.addExpense(
          description: _descCtrl.text,
          amount: amount,
          dateStr: dtStr,
          isCashWalletNote: widget.isCashWallet,
        );
      } else {
        await repo.updateExpense(
          id: widget.existing!.id,
          description: _descCtrl.text,
          amount: amount,
          dateStr: dtStr,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ المصروف بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ المصروف: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final title = isEdit
        ? 'تعديل المصروف'
        : (widget.isCashWallet ? 'إضافة ملاحظة مصاريف الكاش' : 'إضافة مصروف يومي جديد');

    return FormPageScaffold(
      title: title,
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'بيانات المصروف',
              subtitle: widget.isCashWallet
                  ? 'سيتم الحفظ ببادئة (${FactoryLedgerCalculator.cashWalletPrefix}) دون خصم من رصيد الخزينة الفعلي.'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'البيان / الوصف *',
              hint: 'مثال: صيانة ماكينة أو كهرباء',
              controller: _descCtrl,
              focusNode: _descFocus,
              autofocus: !isEdit,
              maxLines: 2,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _amountFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل وصف المصروف' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'المبلغ *',
              hint: '0.00',
              controller: _amountCtrl,
              focusNode: _amountFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                final parsed = AppFormatters.parseNumber(v ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'أدخل مبلغاً أكبر من صفر';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('التاريخ والوقت: ${AppFormatters.formatDateTime(_pickedDt)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _pickedDt,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null && context.mounted) {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(_pickedDt),
                    );
                    if (mounted) {
                      setState(() {
                        _pickedDt = DateTime(
                          d.year,
                          d.month,
                          d.day,
                          t?.hour ?? _pickedDt.hour,
                          t?.minute ?? _pickedDt.minute,
                        );
                        _dirty = true;
                      });
                    }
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

/// Standalone Add/Edit page for Daily Income entries.
class IncomeFormPage extends ConsumerStatefulWidget {
  const IncomeFormPage({super.key, this.existing});

  final DailyIncomeRecord? existing;

  @override
  ConsumerState<IncomeFormPage> createState() => _IncomeFormPageState();
}

class _IncomeFormPageState extends ConsumerState<IncomeFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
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
      final repo = ref.read(treasuryRepositoryProvider);
      final dtStr = AppFormatters.formatDateTime(_pickedDt);
      if (widget.existing == null) {
        await repo.addIncome(
          amount: amount,
          notes: _notesCtrl.text,
          dateStr: dtStr,
        );
      } else {
        await repo.updateIncome(
          id: widget.existing!.id,
          amount: amount,
          notes: _notesCtrl.text,
          dateStr: dtStr,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الإيراد بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الإيراد: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل الإيراد' : 'إضافة إيراد للخزينة',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الإيراد الوارد'),
            const SizedBox(height: AppSpacing.md),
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
                final parsed = AppFormatters.parseNumber(v ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'أدخل مبلغاً أكبر من صفر';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'البيان / الملاحظات *',
              hint: 'مثال: تحصيل عميل أو إيداع خزينة',
              controller: _notesCtrl,
              focusNode: _notesFocus,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل البيان' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('التاريخ والوقت: ${AppFormatters.formatDateTime(_pickedDt)}'),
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
