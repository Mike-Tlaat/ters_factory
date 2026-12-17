import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../domain/logic/factory_ledger_calculator.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';

/// Standalone Add/Edit page for Factory Outputs (`خوارج المصنع`).
class FactoryOutputFormPage extends ConsumerStatefulWidget {
  const FactoryOutputFormPage({
    super.key,
    required this.factoryId,
    this.existing,
  });

  final int factoryId;
  final FactoryOutputRecord? existing;

  @override
  ConsumerState<FactoryOutputFormPage> createState() => _FactoryOutputFormPageState();
}

class _FactoryOutputFormPageState extends ConsumerState<FactoryOutputFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _matTypeFocus = FocusNode();
  final _matQtyFocus = FocusNode();

  late final TextEditingController _itemCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _matTypeCtrl;
  late final TextEditingController _matQtyCtrl;
  late DateTime _date;
  String? _imagePath;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _itemCtrl = TextEditingController(text: e?.itemName ?? '');
    _qtyCtrl = TextEditingController(text: e != null ? '${e.quantity}' : '');
    _matTypeCtrl = TextEditingController(text: e?.materialType ?? '');
    _matQtyCtrl = TextEditingController(
      text: e?.materialQuantity != null ? AppFormatters.formatNumber(e!.materialQuantity!) : '',
    );
    _date = DateTime.tryParse(e?.date ?? '') ?? DateTime.now();
    _imagePath = e?.image;
  }

  @override
  void dispose() {
    _itemFocus.dispose();
    _qtyFocus.dispose();
    _matTypeFocus.dispose();
    _matQtyFocus.dispose();
    _itemCtrl.dispose();
    _qtyCtrl.dispose();
    _matTypeCtrl.dispose();
    _matQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_itemCtrl.text.trim().isEmpty) {
        _itemFocus.requestFocus();
      } else {
        _qtyFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final qty = AppFormatters.parseInt(_qtyCtrl.text) ?? 0;
      await ref
          .read(manufacturingRepositoryProvider)
          .saveFactoryOutput(
            existingId: widget.existing?.id,
            factoryId: widget.factoryId,
            itemName: _itemCtrl.text,
            quantity: qty,
            dateStr: AppFormatters.formatDate(_date),
            image: _imagePath,
            materialType: widget.existing != null && _matTypeCtrl.text.trim().isNotEmpty
                ? _matTypeCtrl.text.trim()
                : null,
            materialQuantity: widget.existing != null
                ? AppFormatters.parseNumber(_matQtyCtrl.text)
                : null,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الخوارج بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الخوارج: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final messenger = ScaffoldMessenger.of(context);
    return FormPageScaffold(
      title: isEdit ? 'تعديل سجل خوارج' : 'تسجيل خوارج جديدة للمصنع',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'بيانات الصنف المسلم'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'اسم الصنف / الموديل *',
                  hint: 'مثال: تيشيرت أوفرسايز',
                  controller: _itemCtrl,
                  focusNode: _itemFocus,
                  autofocus: !isEdit,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _qtyFocus.requestFocus(),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppNumberField(
                  label: 'عدد القطع *',
                  hint: '0',
                  allowDecimal: false,
                  controller: _qtyCtrl,
                  focusNode: _qtyFocus,
                  suffixText: 'قطعة',
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _matTypeFocus.requestFocus(),
                  validator: (v) {
                    final q = AppFormatters.parseInt(v ?? '');
                    if (q == null || q <= 0) return 'أدخل عدداً صحيحاً أكبر من صفر';
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isEdit) ...[
                  const SectionHeader(
                    title: 'بيانات الخامات المسلمة مع أمر الخروج (إن وجدت)',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'نوع الخامة',
                    controller: _matTypeCtrl,
                    focusNode: _matTypeFocus,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _dirty = true),
                    onFieldSubmitted: (_) => _matQtyFocus.requestFocus(),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppNumberField(
                    label: 'كمية الخامة',
                    hint: '0.0',
                    controller: _matQtyCtrl,
                    focusNode: _matQtyFocus,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() => _dirty = true),
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ],
                SectionHeader(title: isEdit ? 'تاريخ الخروج والصورة' : 'تاريخ الخروج'),
                const SizedBox(height: AppSpacing.md),
                const SizedBox(height: AppSpacing.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: Text('تاريخ التسليم: ${AppFormatters.formatDate(_date)}'),
                  trailing: TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        locale: const Locale('ar'),
                      );
                      if (d != null) {
                        setState(() {
                          _date = d;
                          _dirty = true;
                        });
                      }
                    },
                    child: const Text('تغيير'),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final p = await FilePicker.pickFile(type: FileType.image);
                        if (p != null && p.path != null) {
                          final source = File(p.path!);
                          if (await source.length() > 20 * 1024 * 1024) {
                            if (!mounted) return;
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('حجم الصورة يتجاوز الحد الأقصى (20 ميجا).'),
                              ),
                            );
                            return;
                          }
                          final saved = await ImageStorageService.saveImageFile(
                            source,
                            category: 'outputs',
                          );
                          if (mounted) {
                            setState(() {
                              _imagePath = saved;
                              _dirty = true;
                            });
                          }
                        }
                      } catch (e) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(content: Text('تعذر إرفاق الصورة: $e')),
                        );
                      }
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(_imagePath == null ? 'إرفاق صورة (اختياري)' : 'تم إرفاق الصورة ✓'),
                  ),
                ),
              ],
            ),
          ),
          if (_imagePath != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FutureBuilder<File?>(
              future: ImageStorageService.resolveImageFile(_imagePath),
              builder: (context, snapshot) => snapshot.data == null
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Image.file(
                        snapshot.data!,
                        height: 100,
                        fit: BoxFit.contain,
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Standalone Add/Edit page for Factory Returns (`راجع المصنع`).
class FactoryReturnFormPage extends ConsumerStatefulWidget {
  const FactoryReturnFormPage({
    super.key,
    required this.factoryId,
    this.existing,
  });

  final int factoryId;
  final FactoryReturnRecord? existing;

  @override
  ConsumerState<FactoryReturnFormPage> createState() => _FactoryReturnFormPageState();
}

class _FactoryReturnFormPageState extends ConsumerState<FactoryReturnFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _priceFocus = FocusNode();

  late final TextEditingController _itemCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;
  late DateTime _date;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _itemCtrl = TextEditingController(text: e?.itemName ?? '');
    _qtyCtrl = TextEditingController(text: e != null ? '${e.quantity}' : '');
    _priceCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.pricePerUnit) : '',
    );
    _date = DateTime.tryParse(e?.date ?? '') ?? DateTime.now();
  }

  @override
  void dispose() {
    _itemFocus.dispose();
    _qtyFocus.dispose();
    _priceFocus.dispose();
    _itemCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_itemCtrl.text.trim().isEmpty) {
        _itemFocus.requestFocus();
      } else {
        _qtyFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final qty = AppFormatters.parseInt(_qtyCtrl.text) ?? 0;
      await ref
          .read(manufacturingRepositoryProvider)
          .saveFactoryReturn(
            existingId: widget.existing?.id,
            factoryId: widget.factoryId,
            itemName: _itemCtrl.text,
            quantity: qty,
            dateStr: AppFormatters.formatDate(_date),
            manualPricePerUnit: _priceCtrl.text.trim().isEmpty
                ? null
                : AppFormatters.parseNumber(_priceCtrl.text),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ سجل الراجع بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الراجع: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل سجل الراجع' : 'تسجيل راجع (إنتاج مستلم)',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الإنتاج المستلم'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الصنف / الموديل *',
              hint: 'مثال: بنطلون قطن',
              controller: _itemCtrl,
              focusNode: _itemFocus,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _qtyFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'الكمية المستلمة (قطعة) *',
              hint: '0',
              allowDecimal: false,
              controller: _qtyCtrl,
              focusNode: _qtyFocus,
              suffixText: 'قطعة',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _priceFocus.requestFocus(),
              validator: (v) {
                final q = AppFormatters.parseInt(v ?? '');
                if (q == null || q <= 0) return 'أدخل عدداً صحيحاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'سعر القطعة (اختياري — يجلب من التسعيرة تلقائياً)',
              hint: '0.00',
              controller: _priceCtrl,
              focusNode: _priceFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text('التاريخ: ${AppFormatters.formatDate(_date)}'),
              trailing: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (d != null) {
                    setState(() {
                      _date = d;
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

/// Standalone Add page for Factory Thread / Cash Advance inside factory ledger.
class FactoryAdvanceFormPage extends ConsumerStatefulWidget {
  const FactoryAdvanceFormPage({super.key, required this.factoryId});

  final int factoryId;

  @override
  ConsumerState<FactoryAdvanceFormPage> createState() => _FactoryAdvanceFormPageState();
}

class _FactoryAdvanceFormPageState extends ConsumerState<FactoryAdvanceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _cashFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _notesFocus = FocusNode();

  String _type = 'cash';
  String _materialKey = 'thread_colors';
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _cashCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _cashFocus.dispose();
    _qtyFocus.dispose();
    _priceFocus.dispose();
    _notesFocus.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _cashCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _prefillMaterialPrice() async {
    final p = await ref
        .read(manufacturingRepositoryProvider)
        .resolveMaterialUnitPrice(
          factoryId: widget.factoryId,
          itemKey: _materialKey,
        );
    if (!mounted) return;
    setState(() {
      _priceCtrl.text = p > 0 ? AppFormatters.formatNumber(p) : '';
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .saveFactoryAdvance(
            factoryId: widget.factoryId,
            type: _type,
            threadColor: _type == 'thread'
                ? (_materialKey == 'thread_wrapped_rolls'
                      ? 'بكر ملفوف'
                      : FactoryLedgerCalculator.materialKinds[_materialKey]!.label)
                : null,
            threadQuantity: AppFormatters.parseNumber(_qtyCtrl.text),
            threadPricePerKg: AppFormatters.parseNumber(_priceCtrl.text),
            cashAmount: AppFormatters.parseNumber(_cashCtrl.text),
            notes: _notesCtrl.text,
            dateStr: AppFormatters.formatDate(DateTime.now()),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ السلفة بنجاح');
    } catch (e) {
      if (mounted) showAppToast(context, message: e.toString(), isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'تسجيل سلفة مصنع (نقدي / خيوط)',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'نوع السلفة والتفاصيل'),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'cash', label: Text('سلفة نقدية')),
                ButtonSegment(value: 'thread', label: Text('سلفة خيط / أستك')),
              ],
              selected: {_type},
              onSelectionChanged: (s) async {
                setState(() {
                  _type = s.first;
                  _dirty = true;
                });
                if (_type == 'thread') await _prefillMaterialPrice();
              },
            ),
            const SizedBox(height: AppSpacing.md),
            if (_type == 'cash')
              AppNumberField(
                label: 'المبلغ النقدي *',
                hint: '0.00',
                controller: _cashCtrl,
                focusNode: _cashFocus,
                suffixText: 'ج.م',
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _dirty = true),
                onFieldSubmitted: (_) => _notesFocus.requestFocus(),
                validator: (v) {
                  final amt = AppFormatters.parseNumber(v ?? '');
                  if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                  return null;
                },
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _materialKey,
                decoration: const InputDecoration(labelText: 'نوع الخامة'),
                items: FactoryLedgerCalculator.materialKinds.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value.label)))
                    .toList(),
                onChanged: (v) async {
                  setState(() {
                    _materialKey = v ?? 'thread_colors';
                    _dirty = true;
                  });
                  await _prefillMaterialPrice();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppNumberField(
                label: _materialKey == 'thread_wrapped_rolls'
                    ? 'الكمية (عدد صحيح قطع) *'
                    : 'الكمية (كيلو) *',
                hint: '0',
                allowDecimal: _materialKey != 'thread_wrapped_rolls',
                controller: _qtyCtrl,
                focusNode: _qtyFocus,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _dirty = true),
                onFieldSubmitted: (_) => _priceFocus.requestFocus(),
                validator: (v) {
                  final q = AppFormatters.parseNumber(v ?? '');
                  if (q == null || q <= 0) return 'أدخل كمية أكبر من صفر';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppNumberField(
                label: 'سعر الوحدة',
                hint: '0.00',
                controller: _priceCtrl,
                focusNode: _priceFocus,
                suffixText: 'ج.م',
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _dirty = true),
                onFieldSubmitted: (_) => _notesFocus.requestFocus(),
              ),
            ],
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

/// Standalone Add page for Factory Rewards or Discounts.
class FactoryRewardDiscountFormPage extends ConsumerStatefulWidget {
  const FactoryRewardDiscountFormPage({
    super.key,
    required this.factoryId,
    required this.isReward,
  });

  final int factoryId;
  final bool isReward;

  @override
  ConsumerState<FactoryRewardDiscountFormPage> createState() =>
      _FactoryRewardDiscountFormPageState();
}

class _FactoryRewardDiscountFormPageState extends ConsumerState<FactoryRewardDiscountFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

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
      final amount = AppFormatters.parseNumber(_amountCtrl.text) ?? 0;
      final dateStr = AppFormatters.formatDate(DateTime.now());
      final repo = ref.read(manufacturingRepositoryProvider);
      if (widget.isReward) {
        await repo.saveFactoryReward(
          factoryId: widget.factoryId,
          amount: amount,
          notes: _notesCtrl.text,
          dateStr: dateStr,
        );
      } else {
        await repo.saveFactoryDiscount(
          factoryId: widget.factoryId,
          amount: amount,
          notes: _notesCtrl.text,
          dateStr: dateStr,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(
        context,
        message: widget.isReward ? 'تم تسجيل المكافأة' : 'تم تسجيل الخصم',
      );
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر الحفظ: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: widget.isReward ? 'إضافة مكافأة للمصنع' : 'تسجيل خصم على المصنع',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: widget.isReward ? 'تفاصيل المكافأة' : 'تفاصيل الخصم',
            ),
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
                final amt = AppFormatters.parseNumber(v ?? '');
                if (amt == null || amt <= 0) return 'أدخل مبلغاً أكبر من صفر';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'البيان / السبب',
              hint: 'مثال: بونص جودة أو خصم هالك',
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

/// Standalone page for calculating & saving Output vs Return Differences.
class FactoryDifferenceFormPage extends ConsumerStatefulWidget {
  const FactoryDifferenceFormPage({super.key, required this.factoryId});

  final int factoryId;

  @override
  ConsumerState<FactoryDifferenceFormPage> createState() => _FactoryDifferenceFormPageState();
}

class _FactoryDifferenceFormPageState extends ConsumerState<FactoryDifferenceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _outFocus = FocusNode();
  final _retFocus = FocusNode();
  final _itemCtrl = TextEditingController();
  final _outCtrl = TextEditingController();
  final _retCtrl = TextEditingController();

  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _itemFocus.dispose();
    _outFocus.dispose();
    _retFocus.dispose();
    _itemCtrl.dispose();
    _outCtrl.dispose();
    _retCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _itemFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .calculateAndSaveDifference(
            factoryId: widget.factoryId,
            itemName: _itemCtrl.text,
            outputQuantity: AppFormatters.parseInt(_outCtrl.text) ?? 0,
            returnQuantity: AppFormatters.parseInt(_retCtrl.text) ?? 0,
            outputDate: AppFormatters.formatDate(DateTime.now()),
            calcDate: AppFormatters.formatDate(DateTime.now()),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الفرق بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الفرق: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'حساب فرق الخوارج والراجع',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'حفظ الفرق',
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'مقارنة الخوارج بالراجع'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الصنف *',
              hint: 'مثال: تيشيرت',
              controller: _itemCtrl,
              focusNode: _itemFocus,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _outFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'كمية الخوارج المسلمة',
              hint: '0',
              allowDecimal: false,
              controller: _outCtrl,
              focusNode: _outFocus,
              suffixText: 'قطعة',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _retFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'كمية الراجع المستلمة',
              hint: '0',
              allowDecimal: false,
              controller: _retCtrl,
              focusNode: _retFocus,
              suffixText: 'قطعة',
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

/// Standalone Add page for Factory Cash Advance linked with treasury.
class FactoryCashAdvanceFormPage extends ConsumerStatefulWidget {
  const FactoryCashAdvanceFormPage({super.key, required this.factoryId});

  final int factoryId;

  @override
  ConsumerState<FactoryCashAdvanceFormPage> createState() => _FactoryCashAdvanceFormPageState();
}

class _FactoryCashAdvanceFormPageState extends ConsumerState<FactoryCashAdvanceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _type = 'deposit';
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
      final amt = AppFormatters.parseNumber(_amountCtrl.text) ?? 0;
      await ref
          .read(treasuryRepositoryProvider)
          .addFactoryCashAdvance(
            factoryId: widget.factoryId,
            amount: amt,
            dateStr: AppFormatters.formatDateTime(DateTime.now()),
            notes: _notesCtrl.text,
            type: _type,
            repayMethod: _repayMethod,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ سلفة الخزينة بنجاح');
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
    return FormPageScaffold(
      title: 'سلفة خزينة للمصنع',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الحركة النقدية'),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'نوع الحركة'),
              items: const [
                DropdownMenuItem(value: 'deposit', child: Text('سلفة للمصنع (دفع لهم)')),
                DropdownMenuItem(value: 'withdrawal', child: Text('سداد / استرداد من المصنع')),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? 'deposit';
                _dirty = true;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _repayMethod,
              decoration: const InputDecoration(labelText: 'الربط بالخزينة'),
              items: const [
                DropdownMenuItem(value: 'daily', child: Text('ترحيل للخزينة اليومية')),
                DropdownMenuItem(value: 'advances_only', child: Text('سلف فقط')),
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

/// Standalone Add page for Factory Notes.
class FactoryNoteFormPage extends ConsumerStatefulWidget {
  const FactoryNoteFormPage({super.key, required this.factoryId});

  final int factoryId;

  @override
  ConsumerState<FactoryNoteFormPage> createState() => _FactoryNoteFormPageState();
}

class _FactoryNoteFormPageState extends ConsumerState<FactoryNoteFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _noteFocus = FocusNode();
  final _noteCtrl = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _noteFocus.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _noteFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .addFactoryNote(
            factoryId: widget.factoryId,
            note: _noteCtrl.text,
            dateStr: AppFormatters.formatDate(DateTime.now()),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تمت إضافة الملاحظة');
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر الحفظ: $e', isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'إضافة ملاحظة للمصنع',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: AppTextField(
          label: 'الملاحظة *',
          hint: 'اكتب الملاحظة هنا...',
          controller: _noteCtrl,
          focusNode: _noteFocus,
          autofocus: true,
          maxLines: 4,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _dirty = true),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل نص الملاحظة' : null,
        ),
      ),
    );
  }
}

/// Standalone page to set a factory-specific item sewing price.
class FactorySpecificPriceFormPage extends ConsumerStatefulWidget {
  const FactorySpecificPriceFormPage({
    super.key,
    required this.factoryId,
    required this.factoryName,
  });

  final int factoryId;
  final String factoryName;

  @override
  ConsumerState<FactorySpecificPriceFormPage> createState() => _FactorySpecificPriceFormPageState();
}

class _FactorySpecificPriceFormPageState extends ConsumerState<FactorySpecificPriceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _itemCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _itemFocus.dispose();
    _priceFocus.dispose();
    _itemCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _itemFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .upsertFactorySpecificItemPrice(
            factoryId: widget.factoryId,
            itemName: _itemCtrl.text,
            pricePerUnit: AppFormatters.parseNumber(_priceCtrl.text) ?? 0,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تخصيص السعر للمصنع');
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر الحفظ: $e', isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'تخصيص سعر موديل لـ ${widget.factoryName}',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'السعر الخاص بهذا المصنع'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الموديل *',
              hint: 'مثال: جاكيت أو بنطلون',
              controller: _itemCtrl,
              focusNode: _itemFocus,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _priceFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الموديل' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'السعر الخاص *',
              hint: '0.00',
              controller: _priceCtrl,
              focusNode: _priceFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                final p = AppFormatters.parseNumber(v ?? '');
                if (p == null || p <= 0) return 'أدخل سعراً أكبر من صفر';
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
