import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';

/// Standalone Add/Edit page for Raw Materials inventory.
class RawMaterialFormPage extends ConsumerStatefulWidget {
  const RawMaterialFormPage({super.key, this.existing});

  final RawMaterialRecord? existing;

  @override
  ConsumerState<RawMaterialFormPage> createState() => _RawMaterialFormPageState();
}

class _RawMaterialFormPageState extends ConsumerState<RawMaterialFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _unitFocus = FocusNode();
  final _supplierFocus = FocusNode();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _supplierCtrl;

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _qtyCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.quantity) : '',
    );
    _unitCtrl = TextEditingController(text: e?.unit ?? '');
    _supplierCtrl = TextEditingController(text: e?.supplierName ?? '');
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _qtyFocus.dispose();
    _unitFocus.dispose();
    _supplierFocus.dispose();
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _supplierCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_nameCtrl.text.trim().isEmpty) {
        _nameFocus.requestFocus();
      } else if ((AppFormatters.parseNumber(_qtyCtrl.text) ?? -1) < 0) {
        _qtyFocus.requestFocus();
      } else {
        _unitFocus.requestFocus();
      }
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(inventorySalesRepositoryProvider)
          .saveRawMaterial(
            existingId: widget.existing?.id,
            name: _nameCtrl.text,
            quantity: AppFormatters.parseNumber(_qtyCtrl.text) ?? 0,
            unit: _unitCtrl.text.trim().isEmpty ? 'كيلو' : _unitCtrl.text.trim(),
            supplierName: _supplierCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الخامة بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ الخامة: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل خامة' : 'إضافة خامة للمخزن',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات الخامة'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الخامة *',
              hint: 'مثال: قطن سنجل 30/1',
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _qtyFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الخامة' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'الكمية *',
              hint: '0',
              controller: _qtyCtrl,
              focusNode: _qtyFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _unitFocus.requestFocus(),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'أدخل الكمية';
                final parsed = AppFormatters.parseNumber(v);
                if (parsed == null || parsed < 0) return 'أدخل كمية صحيحة';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'الوحدة (متر / كيلو / طن) *',
              hint: 'كيلو',
              controller: _unitCtrl,
              focusNode: _unitFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _supplierFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل وحدة القياس' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'اسم المورد (اختياري)',
              hint: 'مثال: شركة الغزل والنسيج',
              controller: _supplierCtrl,
              focusNode: _supplierFocus,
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

/// Standalone Add/Edit page for Finished Products Catalog.
class ProductFormPage extends ConsumerStatefulWidget {
  const ProductFormPage({super.key, this.existing});

  final ProductRecord? existing;

  @override
  ConsumerState<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends ConsumerState<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _qtyFocus = FocusNode();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _qtyCtrl;
  String? _img;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _codeCtrl = TextEditingController(text: e?.productCode ?? '');
    _qtyCtrl = TextEditingController(
      text: e != null ? '${e.quantity}' : '',
    );
    _img = e?.image;
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _codeFocus.dispose();
    _qtyFocus.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _qtyCtrl.dispose();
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
          .read(inventorySalesRepositoryProvider)
          .saveProduct(
            existingId: widget.existing?.id,
            name: _nameCtrl.text,
            quantity: AppFormatters.parseInt(_qtyCtrl.text) ?? 0,
            productCode: _codeCtrl.text,
            image: _img,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ المنتج بنجاح');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ المنتج: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل منتج' : 'إضافة منتج جاهز',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات المنتج الجاهز'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم المنتج *',
              hint: 'مثال: سويت شيرت قطن',
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _codeFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم المنتج' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'كود الصنف',
              hint: 'مثال: P-104',
              controller: _codeCtrl,
              focusNode: _codeFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _qtyFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppNumberField(
              label: 'الكمية المتاحة',
              hint: '0',
              allowDecimal: false,
              controller: _qtyCtrl,
              focusNode: _qtyFocus,
              suffixText: 'قطعة',
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final parsed = AppFormatters.parseInt(v);
                if (parsed == null || parsed < 0) return 'أدخل عدداً صحيحاً';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final picked = await FilePicker.pickFile(type: FileType.image);
                    if (picked != null && picked.path != null) {
                      final rel = await ImageStorageService.saveImageFile(
                        File(picked.path!),
                        category: 'products',
                      );
                      if (mounted) {
                        setState(() {
                          _img = rel;
                          _dirty = true;
                        });
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      showAppToast(context, message: 'تعذر إرفاق الصورة: $e', isError: true);
                    }
                  }
                },
                icon: const Icon(Icons.image_outlined),
                label: Text(_img == null ? 'إرفاق صورة المنتج' : 'تم حفظ الصورة ✓'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
