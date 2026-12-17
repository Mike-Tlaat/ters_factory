import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';

/// Standalone Add/Edit page for Partner Sewing Factories.
class FactoryFormPage extends ConsumerStatefulWidget {
  const FactoryFormPage({super.key, this.existing});

  final FactoryRecord? existing;

  @override
  ConsumerState<FactoryFormPage> createState() => _FactoryFormPageState();
}

class _FactoryFormPageState extends ConsumerState<FactoryFormPage> {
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
          .read(manufacturingRepositoryProvider)
          .saveFactory(
            id: widget.existing?.id,
            name: _nameCtrl.text,
            phone: _phoneCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ بيانات المصنع بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ المصنع: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل بيانات المصنع' : 'إضافة مصنع جديد',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'بيانات المصنع',
              subtitle: 'أدخل اسم المصنع ورقم الهاتف للتواصل',
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم المصنع *',
              hint: 'مثال: مصنع النور للتريكو',
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              prefixIcon: Icons.factory_outlined,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم المصنع' : null,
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

/// Standalone Edit page for global or factory-specific material unit prices.
class MaterialPriceFormPage extends ConsumerStatefulWidget {
  const MaterialPriceFormPage({
    super.key,
    required this.itemKey,
    required this.label,
    required this.unit,
    this.initialPrice,
    this.factoryId,
  });

  final String itemKey;
  final String label;
  final String unit;
  final double? initialPrice;
  final int? factoryId;

  @override
  ConsumerState<MaterialPriceFormPage> createState() => _MaterialPriceFormPageState();
}

class _MaterialPriceFormPageState extends ConsumerState<MaterialPriceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _priceFocus = FocusNode();
  late final TextEditingController _priceCtrl;

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _priceCtrl = TextEditingController(
      text: widget.initialPrice != null ? AppFormatters.formatNumber(widget.initialPrice!) : '',
    );
  }

  @override
  void dispose() {
    _priceFocus.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _priceFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .setMaterialPrice(
            itemKey: widget.itemKey,
            price: AppFormatters.parseNumber(_priceCtrl.text) ?? 0,
            factoryId: widget.factoryId,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم تحديث سعر ${widget.label}');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ السعر: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPageScaffold(
      title: 'تعديل السعر العام: ${widget.label}',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: widget.label,
              subtitle: 'تحديد السعر لكل ${widget.unit}',
            ),
            const SizedBox(height: AppSpacing.md),
            AppNumberField(
              label: 'السعر لكل ${widget.unit} *',
              hint: '0.00',
              controller: _priceCtrl,
              focusNode: _priceFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final parsed = AppFormatters.parseNumber(v);
                if (parsed == null || parsed < 0) return 'أدخل سعراً صحيحاً';
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Standalone Add/Edit page for global sewing model item prices.
class GlobalItemPriceFormPage extends ConsumerStatefulWidget {
  const GlobalItemPriceFormPage({super.key, this.existing});

  final FactoryItemPriceRecord? existing;

  @override
  ConsumerState<GlobalItemPriceFormPage> createState() => _GlobalItemPriceFormPageState();
}

class _GlobalItemPriceFormPageState extends ConsumerState<GlobalItemPriceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _priceFocus = FocusNode();
  late final TextEditingController _itemCtrl;
  late final TextEditingController _priceCtrl;

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _itemCtrl = TextEditingController(text: widget.existing?.itemName ?? '');
    _priceCtrl = TextEditingController(
      text: widget.existing != null
          ? AppFormatters.formatNumber(widget.existing!.pricePerUnit)
          : '',
    );
  }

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
      if (_itemCtrl.text.trim().isEmpty) {
        _itemFocus.requestFocus();
      } else {
        _priceFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(manufacturingRepositoryProvider)
          .upsertGlobalItemPrice(
            _itemCtrl.text,
            AppFormatters.parseNumber(_priceCtrl.text) ?? 0,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ تسعيرة الموديل');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ التسعيرة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل سعر صنف عام' : 'إضافة سعر صنف عام',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'تسعيرة الموديل العامة',
              subtitle: 'تُطبق تلقائياً عند تسجيل الراجع إذا لم يُحدد سعر خاص للمصنع',
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الموديل / الكلمة الأولى *',
              hint: 'مثال: تيشيرت أو بنطلون',
              controller: _itemCtrl,
              focusNode: _itemFocus,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _priceFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الموديل' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'سعر القطعة *',
              hint: '0.00',
              controller: _priceCtrl,
              focusNode: _priceFocus,
              suffixText: 'ج.م',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                final parsed = AppFormatters.parseNumber(v ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'أدخل سعراً أكبر من صفر';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
