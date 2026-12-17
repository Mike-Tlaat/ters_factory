import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../../domain/logic/invoice_calculator.dart';
import '../../core/theme/theme_presets.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';

class _DraftInvoiceLine {
  _DraftInvoiceLine({
    this.productId,
    this.name = '',
    this.code = '',
    this.sacks = 0,
    this.sackDozens = 0,
    this.pieces = 0,
    this.unitPrice = 0,
  });

  int? productId;
  String name;
  String code;
  int sacks;
  int sackDozens;
  int pieces;
  double unitPrice;
}

/// Standalone Add/Edit page for Regular Client Sales Invoices.
class ClientInvoiceFormPage extends ConsumerStatefulWidget {
  const ClientInvoiceFormPage({
    super.key,
    this.existing,
    required this.initialLines,
    required this.catalog,
  });

  final ClientInvoiceRecord? existing;
  final List<SoldProductRecord> initialLines;
  final List<ProductRecord> catalog;

  @override
  ConsumerState<ClientInvoiceFormPage> createState() => _ClientInvoiceFormPageState();
}

class _ClientInvoiceFormPageState extends ConsumerState<ClientInvoiceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _clientNameFocus = FocusNode();
  final _phoneFocus = FocusNode();

  late final TextEditingController _clientNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _discountCtrl;
  late final TextEditingController _discountNoteCtrl;
  late final TextEditingController _addCtrl;
  late final TextEditingController _addNoteCtrl;
  late DateTime _saleDate;
  late List<_DraftInvoiceLine> _lines;

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _clientNameCtrl = TextEditingController(text: e?.clientName ?? '');
    _phoneCtrl = TextEditingController(text: e?.clientPhone ?? '');
    _discountCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.discountAmount) : '',
    );
    _discountNoteCtrl = TextEditingController(text: e?.discountNote ?? '');
    _addCtrl = TextEditingController(
      text: e != null ? AppFormatters.formatNumber(e.additionalAmount) : '',
    );
    _addNoteCtrl = TextEditingController(text: e?.additionalAmountNote ?? '');
    _saleDate = AppFormatters.parseFlexibleDateTime(e?.saleDate) ?? DateTime.now();

    if (widget.initialLines.isEmpty) {
      _lines = [_DraftInvoiceLine()];
    } else {
      _lines = widget.initialLines
          .map(
            (l) => _DraftInvoiceLine(
              productId: l.productId,
              name: l.productName,
              code: l.productCode ?? '',
              sacks: l.sacks,
              sackDozens: l.sackDozens,
              pieces: l.pieces,
              unitPrice: l.unitPrice,
            ),
          )
          .toList();
    }
  }

  @override
  void dispose() {
    _clientNameFocus.dispose();
    _phoneFocus.dispose();
    _clientNameCtrl.dispose();
    _phoneCtrl.dispose();
    _discountCtrl.dispose();
    _discountNoteCtrl.dispose();
    _addCtrl.dispose();
    _addNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _clientNameFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final discount = AppFormatters.parseNumber(_discountCtrl.text) ?? 0;
      final additional = AppFormatters.parseNumber(_addCtrl.text) ?? 0;
      await ref
          .read(inventorySalesRepositoryProvider)
          .saveClientInvoice(
            existingId: widget.existing?.id,
            clientName: _clientNameCtrl.text,
            clientPhone: _phoneCtrl.text,
            saleDate: AppFormatters.formatDate(_saleDate),
            discountAmount: discount,
            discountNote: _discountNoteCtrl.text,
            additionalAmount: additional,
            additionalAmountNote: _addNoteCtrl.text,
            lines: _lines
                .map(
                  (l) => InvoiceLineInput(
                    productId: l.productId,
                    productName: l.name,
                    productCode: l.code,
                    sacks: l.sacks,
                    sackDozens: l.sackDozens,
                    pieces: l.pieces,
                    unitPrice: l.unitPrice,
                  ),
                )
                .toList(),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ الفاتورة بنجاح');
    } catch (e) {
      if (mounted) showAppToast(context, message: e.toString(), isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    double subtotal = 0;
    for (final l in _lines) {
      subtotal += InvoiceCalculator.computeLine(
        sacks: l.sacks,
        sackDozens: l.sackDozens,
        pieces: l.pieces,
        unitPrice: l.unitPrice,
      ).lineTotal;
    }
    final discount = AppFormatters.parseNumber(_discountCtrl.text) ?? 0;
    final additional = AppFormatters.parseNumber(_addCtrl.text) ?? 0;
    final grandTotal = InvoiceCalculator.calculateGrandTotal(
      subtotal: subtotal,
      discountAmount: discount,
      additionalAmount: additional,
    );

    return FormPageScaffold(
      title: isEdit ? 'تعديل فاتورة #${widget.existing!.id}' : 'فاتورة مبيعات جديدة',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'حفظ الفاتورة',
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'بيانات العميل والتاريخ'),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'اسم العميل *',
                  hint: 'مثال: محلات السلام',
                  controller: _clientNameCtrl,
                  focusNode: _clientNameFocus,
                  autofocus: !isEdit,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                  onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم العميل' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'رقم الهاتف',
                  hint: '01xxxxxxxxx',
                  controller: _phoneCtrl,
                  focusNode: _phoneFocus,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _dirty = true),
                ),
                const SizedBox(height: AppSpacing.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range),
                  title: Text('تاريخ الفاتورة: ${AppFormatters.formatDate(_saleDate)}'),
                  trailing: TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _saleDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        locale: const Locale('ar'),
                      );
                      if (d != null) {
                        setState(() {
                          _saleDate = d;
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
          const SizedBox(height: AppSpacing.md),
          SectionHeader(
            title: 'أصناف الفاتورة (${_lines.length})',
            trailing: OutlinedButton.icon(
              onPressed: () => setState(() {
                _lines.add(_DraftInvoiceLine());
                _dirty = true;
              }),
              icon: const Icon(Icons.add),
              label: const Text('إضافة صنف'),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ..._lines.asMap().entries.map((entry) {
            final idx = entry.key;
            final line = entry.value;
            final calc = InvoiceCalculator.computeLine(
              sacks: line.sacks,
              sackDozens: line.sackDozens,
              pieces: line.pieces,
              unitPrice: line.unitPrice,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                compact: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'البند #${idx + 1} (${calc.totalPieces} قطعة = ${AppFormatters.formatCurrency(calc.lineTotal)})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (_lines.length > 1)
                          IconButton(
                            tooltip: 'حذف البند',
                            icon: Icon(
                              Icons.delete_outline,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            onPressed: () => setState(() {
                              _lines.removeAt(idx);
                              _dirty = true;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextFormField(
                      initialValue: line.name,
                      decoration: const InputDecoration(
                        labelText: 'اسم الصنف *',
                        hintText: 'مثال: سويت شيرت قطن',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
                      onChanged: (v) {
                        line.name = v;
                        _dirty = true;
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            initialValue: isEdit ? '${line.sacks}' : '',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              NumericTextInputFormatter(allowDecimal: false),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'شكاير',
                              hintText: '0',
                            ),
                            onChanged: (v) => setState(() {
                              line.sacks = AppFormatters.parseInt(v) ?? 0;
                              _dirty = true;
                            }),
                          ),
                        ),
                        SizedBox(
                          width: 115,
                          child: TextFormField(
                            initialValue: isEdit ? '${line.sackDozens}' : '',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              NumericTextInputFormatter(allowDecimal: false),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'دست/شكارة',
                              hintText: '0',
                            ),
                            onChanged: (v) => setState(() {
                              line.sackDozens = AppFormatters.parseInt(v) ?? 0;
                              _dirty = true;
                            }),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            initialValue: isEdit ? '${line.pieces}' : '',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              NumericTextInputFormatter(allowDecimal: false),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'قطع مفردة',
                              hintText: '0',
                            ),
                            onChanged: (v) => setState(() {
                              line.pieces = AppFormatters.parseInt(v) ?? 0;
                              _dirty = true;
                            }),
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: TextFormField(
                            initialValue: isEdit ? AppFormatters.formatNumber(line.unitPrice) : '',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [NumericTextInputFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'سعر القطعة',
                              hintText: '0.00',
                            ),
                            onChanged: (v) => setState(() {
                              line.unitPrice = AppFormatters.parseNumber(v) ?? 0;
                              _dirty = true;
                            }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'التسويات والإجمالي'),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: 170,
                      child: AppNumberField(
                        label: 'الخصم',
                        hint: '0.00',
                        controller: _discountCtrl,
                        suffixText: 'ج.م',
                        onChanged: (_) => setState(() => _dirty = true),
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: AppNumberField(
                        label: 'مبلغ إضافي',
                        hint: '0.00',
                        controller: _addCtrl,
                        suffixText: 'ج.م',
                        onChanged: (_) => setState(() => _dirty = true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'الإجمالي النهائي: ${AppFormatters.formatCurrency(grandTotal)}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone Add/Edit page for Private/VIP Wholesale Clients.
class SpecialClientFormPage extends ConsumerStatefulWidget {
  const SpecialClientFormPage({super.key, this.existing});

  final SpecialClientRecord? existing;

  @override
  ConsumerState<SpecialClientFormPage> createState() => _SpecialClientFormPageState();
}

class _SpecialClientFormPageState extends ConsumerState<SpecialClientFormPage> {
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
          .read(inventorySalesRepositoryProvider)
          .saveSpecialClient(
            id: widget.existing?.id,
            name: _nameCtrl.text,
            phone: _phoneCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ بيانات العميل الخاص');
    } catch (e) {
      if (mounted) {
        showAppToast(context, message: 'تعذر حفظ العميل: $e', isError: true);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormPageScaffold(
      title: isEdit ? 'تعديل عميل خاص' : 'إضافة عميل حساب خاص',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات العميل الخاص'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم العميل *',
              hint: 'مثال: شركة التوزيع الكبرى',
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم العميل' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'رقم الهاتف',
              hint: '01xxxxxxxxx',
              controller: _phoneCtrl,
              focusNode: _phoneFocus,
              keyboardType: TextInputType.phone,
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

/// Standalone Add page for Special Invoices tied to a VIP client account.
class SpecialInvoiceFormPage extends ConsumerStatefulWidget {
  const SpecialInvoiceFormPage({super.key, required this.clients});

  final List<SpecialClientRecord> clients;

  @override
  ConsumerState<SpecialInvoiceFormPage> createState() => _SpecialInvoiceFormPageState();
}

class _SpecialInvoiceFormPageState extends ConsumerState<SpecialInvoiceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _sacksFocus = FocusNode();
  final _dozFocus = FocusNode();
  final _piecesFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _discountFocus = FocusNode();
  final _addFocus = FocusNode();

  late int _selectedClientId;
  final _itemCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _sacksCtrl = TextEditingController();
  final _dozCtrl = TextEditingController();
  final _piecesCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  final _addCtrl = TextEditingController();

  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedClientId = widget.clients.first.id;
  }

  @override
  void dispose() {
    _itemFocus.dispose();
    _codeFocus.dispose();
    _sacksFocus.dispose();
    _dozFocus.dispose();
    _piecesFocus.dispose();
    _priceFocus.dispose();
    _discountFocus.dispose();
    _addFocus.dispose();
    _itemCtrl.dispose();
    _codeCtrl.dispose();
    _sacksCtrl.dispose();
    _dozCtrl.dispose();
    _piecesCtrl.dispose();
    _priceCtrl.dispose();
    _discountCtrl.dispose();
    _addCtrl.dispose();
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
          .read(inventorySalesRepositoryProvider)
          .saveSpecialInvoice(
            clientId: _selectedClientId,
            saleDate: AppFormatters.formatDate(DateTime.now()),
            discountAmount: AppFormatters.parseNumber(_discountCtrl.text) ?? 0,
            additionalAmount: AppFormatters.parseNumber(_addCtrl.text) ?? 0,
            lines: [
              InvoiceLineInput(
                productName: _itemCtrl.text,
                productCode: _codeCtrl.text,
                sacks: AppFormatters.parseInt(_sacksCtrl.text) ?? 0,
                sackDozens: AppFormatters.parseInt(_dozCtrl.text) ?? 0,
                pieces: AppFormatters.parseInt(_piecesCtrl.text) ?? 0,
                unitPrice: AppFormatters.parseNumber(_priceCtrl.text) ?? 0,
              ),
            ],
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(
        context,
        message: 'تم حفظ الفاتورة الخاصة وترحيلها لحساب العميل',
      );
    } catch (e) {
      if (mounted) showAppToast(context, message: e.toString(), isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final sacks = AppFormatters.parseInt(_sacksCtrl.text) ?? 0;
    final doz = AppFormatters.parseInt(_dozCtrl.text) ?? 0;
    final pieces = AppFormatters.parseInt(_piecesCtrl.text) ?? 0;
    final unitPrice = AppFormatters.parseNumber(_priceCtrl.text) ?? 0;
    final discount = AppFormatters.parseNumber(_discountCtrl.text) ?? 0;
    final additional = AppFormatters.parseNumber(_addCtrl.text) ?? 0;

    final calc = InvoiceCalculator.computeLine(
      sacks: sacks,
      sackDozens: doz,
      pieces: pieces,
      unitPrice: unitPrice,
    );
    final gt = InvoiceCalculator.calculateGrandTotal(
      subtotal: calc.lineTotal,
      discountAmount: discount,
      additionalAmount: additional,
    );

    return FormPageScaffold(
      title: 'إنشاء فاتورة خاصة (وترحيل لحساب العميل)',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      saveLabel: 'حفظ الفاتورة',
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'العميل والصنف'),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  initialValue: _selectedClientId,
                  decoration: const InputDecoration(labelText: 'العميل الخاص'),
                  items: widget.clients
                      .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _selectedClientId = v ?? _selectedClientId;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'اسم الصنف *',
                        hint: 'مثال: جاكيت مبطن',
                        controller: _itemCtrl,
                        focusNode: _itemFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _codeFocus.requestFocus(),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    SizedBox(
                      width: 120,
                      child: AppTextField(
                        label: 'الكود',
                        hint: 'مثال: A-12',
                        controller: _codeCtrl,
                        focusNode: _codeFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _sacksFocus.requestFocus(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'جلب السعر من كتالوج العميل',
                      icon: const Icon(Icons.price_check),
                      onPressed: () async {
                        final matched = await repo.resolveSpecialPrice(
                          clientId: _selectedClientId,
                          productName: _itemCtrl.text,
                          productCode: _codeCtrl.text,
                        );
                        if (matched != null && mounted) {
                          setState(() {
                            _priceCtrl.text = AppFormatters.formatNumber(matched.pricePerUnit);
                            _dirty = true;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'الكميات والأسعار'),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: 150,
                      child: AppNumberField(
                        label: 'شكاير',
                        hint: '0',
                        allowDecimal: false,
                        controller: _sacksCtrl,
                        focusNode: _sacksFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _dozFocus.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: AppNumberField(
                        label: 'دست/شكارة',
                        hint: '0',
                        allowDecimal: false,
                        controller: _dozCtrl,
                        focusNode: _dozFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _piecesFocus.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: AppNumberField(
                        label: 'قطع مفردة',
                        hint: '0',
                        allowDecimal: false,
                        controller: _piecesCtrl,
                        focusNode: _piecesFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _priceFocus.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: 160,
                      child: AppNumberField(
                        label: 'سعر القطعة',
                        hint: '0.00',
                        controller: _priceCtrl,
                        focusNode: _priceFocus,
                        suffixText: 'ج.م',
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _discountFocus.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: AppNumberField(
                        label: 'الخصم',
                        hint: '0.00',
                        controller: _discountCtrl,
                        focusNode: _discountFocus,
                        suffixText: 'ج.م',
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _addFocus.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: AppNumberField(
                        label: 'مبلغ إضافي',
                        hint: '0.00',
                        controller: _addCtrl,
                        focusNode: _addFocus,
                        suffixText: 'ج.م',
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() => _dirty = true),
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'القطع: ${calc.totalPieces} | الصافي النهائي: ${AppFormatters.formatCurrency(gt)}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone Add page for Special Client Item Price entries.
class SpecialPriceFormPage extends ConsumerStatefulWidget {
  const SpecialPriceFormPage({super.key, required this.clientId});

  final int clientId;

  @override
  ConsumerState<SpecialPriceFormPage> createState() => _SpecialPriceFormPageState();
}

class _SpecialPriceFormPageState extends ConsumerState<SpecialPriceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _itemFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _itemCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _itemFocus.dispose();
    _codeFocus.dispose();
    _priceFocus.dispose();
    _itemCtrl.dispose();
    _codeCtrl.dispose();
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
          .read(inventorySalesRepositoryProvider)
          .saveSpecialClientPrice(
            clientId: widget.clientId,
            itemName: _itemCtrl.text,
            productCode: _codeCtrl.text,
            pricePerUnit: AppFormatters.parseNumber(_priceCtrl.text) ?? 0,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      popFormWithToast(context, message: 'تم حفظ التسعيرة الخاصة');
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
    return FormPageScaffold(
      title: 'إضافة تسعيرة صنف خاصة بالعميل',
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'بيانات تسعيرة العميل'),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'اسم الصنف *',
              hint: 'مثال: بنطلون جينز',
              controller: _itemCtrl,
              focusNode: _itemFocus,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _codeFocus.requestFocus(),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل اسم الصنف' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'الكود (اختياري)',
              hint: 'مثال: J-20',
              controller: _codeCtrl,
              focusNode: _codeFocus,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _dirty = true),
              onFieldSubmitted: (_) => _priceFocus.requestFocus(),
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

/// Standalone Add page for Special Client Account Entry (payment or old balance).
class ClientAccountEntryFormPage extends ConsumerStatefulWidget {
  const ClientAccountEntryFormPage({
    super.key,
    required this.client,
    required this.entryType,
    this.existing,
  });

  final SpecialClientRecord client;
  final String entryType;
  final SpecialClientAccountEntryRecord? existing;

  @override
  ConsumerState<ClientAccountEntryFormPage> createState() => _ClientAccountEntryFormPageState();
}

class _ClientAccountEntryFormPageState extends ConsumerState<ClientAccountEntryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late String _entryType;
  late String _direction;
  late DateTime _entryDate;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _entryType = existing?.entryType ?? widget.entryType;
    _direction = existing?.direction ?? (_entryType == 'payment' ? 'credit' : 'debit');
    _amountCtrl.text = existing == null ? '' : AppFormatters.formatNumber(existing.amount);
    _notesCtrl.text = existing?.notes ?? '';
    _entryDate = DateTime.tryParse(existing?.createdAt ?? '') ?? DateTime.now();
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
      final amt = AppFormatters.parseNumber(_amountCtrl.text) ?? -1;
      final repository = ref.read(inventorySalesRepositoryProvider);
      if (widget.existing == null) {
        final now = DateTime.now();
        final createdAt = AppFormatters.formatDateTime(
          DateTime(
            _entryDate.year,
            _entryDate.month,
            _entryDate.day,
            now.hour,
            now.minute,
            now.second,
          ),
        );
        await repository.addClientAccountEntry(
          clientId: widget.client.id,
          entryType: _entryType,
          direction: _direction,
          amount: amt,
          notes: _notesCtrl.text,
          dateStr: createdAt,
        );
      } else {
        await repository.updateClientAccountEntry(
          entryId: widget.existing!.id,
          clientId: widget.client.id,
          amount: amt,
          direction: _direction,
          notes: _notesCtrl.text,
          dateStr: AppFormatters.formatDate(_entryDate),
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      final successMessage = widget.existing != null
          ? 'تم حفظ التعديلات'
          : (_entryType == 'payment'
                ? 'تم حفظ الدفعة وقيدها بالحساب'
                : 'تم حفظ الرصيد وترحيله للحساب');
      popFormWithToast(context, message: successMessage);
    } catch (e) {
      if (mounted) showAppToast(context, message: 'تعذر الحفظ: $e', isError: true);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final isPayment = _entryType == 'payment';
    return FormPageScaffold(
      title: isEdit
          ? 'تعديل حركة مالية: ${widget.client.name}'
          : (isPayment
                ? 'تسجيل سداد نقدي: ${widget.client.name}'
                : 'تسجيل رصيد سابق / تسوية: ${widget.client.name}'),
      formKey: _formKey,
      isSaving: _saving,
      hasUnsavedChanges: _dirty,
      onSave: _submit,
      saveLabel: isEdit
          ? 'حفظ التعديلات'
          : (isPayment ? 'حفظ الدفعة وقيدها بالحساب' : 'حفظ الرصيد وترحيله للحساب'),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: isEdit
                  ? 'بيانات القيد المالي'
                  : (isPayment ? 'بيانات الدفعة المسددة' : 'بيانات الرصيد السابق'),
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(
                '${isEdit ? 'تاريخ القيد' : (isPayment ? 'تاريخ السداد' : 'تاريخ القيد')}: ${AppFormatters.formatDate(_entryDate)}',
              ),
              trailing: TextButton(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _entryDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    locale: const Locale('ar'),
                  );
                  if (date != null) {
                    setState(() {
                      _entryDate = date;
                      _dirty = true;
                    });
                  }
                },
                child: const Text('تغيير'),
              ),
            ),
            if (!isPayment) ...[
              const SizedBox(height: AppSpacing.sm),
              const Text('طبيعة الرصيد السابق'),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'debit', label: Text('عليه مبلغ للمصنع')),
                  ButtonSegment(value: 'credit', label: Text('له مبلغ عند المصنع / دفع زيادة')),
                ],
                selected: {_direction},
                onSelectionChanged: (value) => setState(() {
                  _direction = value.first;
                  _dirty = true;
                }),
              ),
            ],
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

/// Standalone full page for viewing Special Client Account Ledger & entries.
class ClientAccountLedgerPage extends ConsumerWidget {
  const ClientAccountLedgerPage({super.key, required this.client});

  final SpecialClientRecord client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final colors = context.erpColors;

    return StreamBuilder<List<SpecialClientAccountEntryRecord>>(
      stream: repo.watchClientAccountEntries(client.id),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text('كشف حساب: ${client.name}')),
            body: ErrorView(message: 'تعذر تحميل كشف الحساب: ${snap.error}'),
          );
        }
        final entries = snap.data ?? const [];
        final totalDebit = entries
            .where((entry) => entry.direction == 'debit')
            .fold<double>(0, (total, entry) => total + entry.amount);
        final totalCredit = entries
            .where((entry) => entry.direction == 'credit')
            .fold<double>(0, (total, entry) => total + entry.amount);
        double running = 0;
        final chronologicalRows = entries.map((e) {
          running = InvoiceCalculator.applyAccountEntry(
            currentBalance: running,
            direction: e.direction,
            amount: e.amount,
          );
          return (entry: e, balanceAfter: running);
        }).toList();
        final runningRows = chronologicalRows.reversed.toList();

        return Scaffold(
          appBar: AppBar(
            title: Text('كشف حساب: ${client.name}'),
            actions: [
              IconButton(
                tooltip: 'مشاركة كشف الحساب',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => _shareClientLedgerStatement(
                  context: context,
                  client: client,
                  rows: runningRows,
                  totalDebit: totalDebit,
                  totalCredit: totalCredit,
                  factoryName:
                      ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس',
                  repository: repo,
                ),
              ),
              IconButton(
                tooltip: 'طباعة كشف الحساب PDF',
                icon: const Icon(Icons.print_rounded),
                onPressed: () async {
                  final fn =
                      ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
                  await PdfExportService.showPrintPreviewPage(
                    context,
                    report: PrintableReportData(
                      factoryName: fn,
                      title: 'كشف حساب العميل: ${client.name}',
                      summaryCards: [
                        (
                          label: 'إجمالي المشتريات (عليك)',
                          value: AppFormatters.formatCurrency(totalDebit),
                        ),
                        (
                          label: 'إجمالي المسدد (لك)',
                          value: AppFormatters.formatCurrency(totalCredit),
                        ),
                        (
                          label: 'الرصيد الصافي المتبقي',
                          value: AppFormatters.formatCurrency(running),
                        ),
                      ],
                      headers: const [
                        'التاريخ',
                        'البيان',
                        'الحركة',
                        'المبلغ',
                        'الرصيد بعد الحركة',
                      ],
                      rows: runningRows
                          .map(
                            (r) => [
                              r.entry.createdAt,
                              r.entry.notes ?? r.entry.entryType,
                              r.entry.direction == 'debit' ? 'عليه (مدين)' : 'سداد (دائن)',
                              AppFormatters.formatNumber(r.entry.amount),
                              AppFormatters.formatNumber(r.balanceAfter),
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
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              'إجمالي المشتريات (عليك): ${AppFormatters.formatCurrency(totalDebit)}',
                            ),
                            Text(
                              'إجمالي المسدد (لك): ${AppFormatters.formatCurrency(totalCredit)}',
                            ),
                            Text(
                              'الرصيد الصافي المتبقي: ${AppFormatters.formatCurrency(running)}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: running >= 0 ? colors.danger : colors.save,
                              ),
                            ),
                            Text('عدد الحركات: ${runningRows.length}'),
                          ],
                        ),
                        PrimaryButton(
                          label: 'تسجيل سداد نقدي',
                          icon: Icons.payments_outlined,
                          backgroundColor: colors.add,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => ClientAccountEntryFormPage(
                                client: client,
                                entryType: 'payment',
                              ),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => ClientAccountEntryFormPage(
                                client: client,
                                entryType: 'old_balance',
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.history),
                          label: const Text('تسجيل رصيد سابق / تسوية'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  EnterpriseDataTable<
                    ({SpecialClientAccountEntryRecord entry, double balanceAfter})
                  >(
                    items: runningRows,
                    emptyIcon: Icons.account_balance_outlined,
                    emptyMessage: 'لا توجد قيود مسجلة في حساب العميل',
                    mobileCardBuilder: (ctx, r) => AppCard(
                      compact: true,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${r.entry.notes ?? r.entry.entryType} • ${AppFormatters.formatCurrency(r.entry.amount)}',
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        subtitle: Text(
                          '${r.entry.createdAt} • الرصيد: ${AppFormatters.formatCurrency(r.balanceAfter)}',
                        ),
                        trailing: r.entry.relatedInvoiceId != null
                            ? IconButton(
                                tooltip: 'عرض وطباعة الفاتورة',
                                icon: const Icon(Icons.receipt_long_outlined),
                                onPressed: () => _printSpecialInvoice(
                                  context,
                                  ref,
                                  r.entry.relatedInvoiceId!,
                                ),
                              )
                            : IconButton(
                                icon: Icon(Icons.delete_outline, color: colors.danger),
                                onPressed: () => repo.deleteClientAccountEntry(r.entry.id),
                              ),
                      ),
                    ),
                    columns: [
                      EnterpriseColumn(
                        label: 'التاريخ',
                        cellBuilder: (_, r) => Text(r.entry.createdAt),
                      ),
                      EnterpriseColumn(
                        label: 'البيان',
                        cellBuilder: (_, r) => Text(r.entry.notes ?? r.entry.entryType),
                      ),
                      EnterpriseColumn(
                        label: 'نوع الحركة',
                        cellBuilder: (_, r) => Chip(
                          label: Text(
                            r.entry.direction == 'debit' ? 'مدين (+)' : 'دائن (-)',
                          ),
                          backgroundColor:
                              (r.entry.direction == 'debit' ? colors.danger : colors.save)
                                  .withValues(alpha: 0.14),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'المبلغ',
                        numeric: true,
                        cellBuilder: (_, r) => Text(AppFormatters.formatCurrency(r.entry.amount)),
                      ),
                      EnterpriseColumn(
                        label: 'الرصيد التراكمي',
                        numeric: true,
                        cellBuilder: (_, r) => Text(
                          AppFormatters.formatCurrency(r.balanceAfter),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      EnterpriseColumn(
                        label: 'الفاتورة',
                        cellBuilder: (ctx, r) => r.entry.relatedInvoiceId == null
                            ? const Text('-')
                            : TextButton.icon(
                                onPressed: () => _printSpecialInvoice(
                                  ctx,
                                  ref,
                                  r.entry.relatedInvoiceId!,
                                ),
                                icon: const Icon(Icons.receipt_long_outlined, size: 17),
                                label: Text('عرض الفاتورة #${r.entry.relatedInvoiceId}'),
                              ),
                      ),
                      EnterpriseColumn(
                        label: 'إجراءات',
                        cellBuilder: (ctx, r) => r.entry.relatedInvoiceId != null
                            ? const Text('-')
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'تعديل',
                                    icon: Icon(Icons.edit_outlined, color: colors.edit),
                                    onPressed: () => Navigator.of(ctx).push(
                                      MaterialPageRoute<bool>(
                                        builder: (_) => ClientAccountEntryFormPage(
                                          client: client,
                                          entryType: r.entry.entryType,
                                          existing: r.entry,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'حذف',
                                    icon: Icon(Icons.delete_outline, color: colors.danger),
                                    onPressed: () => repo.deleteClientAccountEntry(r.entry.id),
                                  ),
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

typedef _ClientLedgerRunningRow = ({
  SpecialClientAccountEntryRecord entry,
  double balanceAfter,
});

String _escapeHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _clientEntryTypeLabel(String type) => switch (type) {
  'invoice' => 'فاتورة مبيعات',
  'payment' => 'سداد نقدي / دفعة',
  'old_balance' => 'رصيد سابق / تسوية',
  _ => type,
};

Future<void> _shareClientLedgerStatement({
  required BuildContext context,
  required SpecialClientRecord client,
  required List<_ClientLedgerRunningRow> rows,
  required double totalDebit,
  required double totalCredit,
  required String factoryName,
  required InventorySalesRepository repository,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final invoiceDetails =
        <
          int,
          ({
            SpecialInvoiceRecord invoice,
            SpecialClientRecord client,
            List<SpecialSoldProductRecord> lines,
          })
        >{};
    for (final invoiceId
        in rows.map((row) => row.entry.relatedInvoiceId).whereType<int>().toSet()) {
      invoiceDetails[invoiceId] = await repository.getSpecialInvoiceDetails(invoiceId);
    }

    final buffer = StringBuffer()
      ..write(
        '''<!doctype html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>كشف حساب: ${_escapeHtml(client.name)}</title>
<style>body{font-family:Arial,sans-serif;max-width:1000px;margin:24px auto;padding:0 12px;color:#17202a}h1{font-size:24px}table{width:100%;border-collapse:collapse;margin-top:20px}th,td{border:1px solid #cbd5e1;padding:8px;text-align:right}th{background:#e2e8f0}.totals{display:flex;gap:12px;flex-wrap:wrap}.total{padding:10px;border:1px solid #cbd5e1;min-width:180px}.signatures{display:flex;justify-content:space-around;margin-top:50px}@media print{body{margin:0}}</style></head>
<body><h1>كشف حساب: ${_escapeHtml(client.name)}</h1>
<p>${_escapeHtml(client.phone ?? 'لا يوجد هاتف مسجل')} | ${_escapeHtml(factoryName)}</p>
<div class="totals"><div class="total">إجمالي المبالغ المطلوبة من العميل: ${AppFormatters.formatNumber(totalDebit)} ج.م</div>
<div class="total">إجمالي المبالغ التي دفعها العميل: ${AppFormatters.formatNumber(totalCredit)} ج.م</div>
<div class="total">الرصيد الصافي النهائي: ${AppFormatters.formatNumber((totalDebit - totalCredit).abs())} ج.م<br>${totalDebit > totalCredit
            ? 'على العميل مبلغ للمصنع'
            : totalDebit < totalCredit
            ? 'للعميل مبلغ عند المصنع (دفع زيادة)'
            : 'الحساب خالص بالكامل (0.00)'}</div></div>
<table><thead><tr><th>التاريخ والوقت</th><th>نوع الحركة</th><th>المبلغ</th><th>الطبيعة</th><th>الفاتورة المرتبطة</th><th>الملاحظات</th></tr></thead><tbody>''',
      );

    for (final row in rows) {
      final entry = row.entry;
      buffer.write(
        '<tr><td>${_escapeHtml(entry.createdAt)}</td>'
        '<td>${_escapeHtml(_clientEntryTypeLabel(entry.entryType))}</td>'
        '<td>${AppFormatters.formatNumber(entry.amount)} ج.م</td>'
        '<td>${entry.direction == 'debit' ? 'مبلغ مطلوب من العميل' : 'مبلغ دفعه العميل'}</td>'
        '<td>${entry.relatedInvoiceId == null ? '-' : '<a href="#invoice-${entry.relatedInvoiceId}">فاتورة #${entry.relatedInvoiceId}</a>'}</td>'
        '<td>${_escapeHtml(entry.notes?.trim().isNotEmpty == true ? entry.notes! : '-')}</td></tr>',
      );
    }
    buffer.write('</tbody></table>');
    for (final details in invoiceDetails.values) {
      buffer.write(
        '<section id="invoice-${details.invoice.id}"><h2>فاتورة مبيعات خاصة #${details.invoice.id}</h2>'
        '<p>العميل: ${_escapeHtml(details.client.name)} | التاريخ: ${_escapeHtml(details.invoice.saleDate)}</p>'
        '<table><thead><tr><th>الصنف</th><th>شوالات</th><th>دست</th><th>قطع</th><th>سعر القطعة</th><th>الإجمالي</th></tr></thead><tbody>',
      );
      for (final line in details.lines) {
        buffer.write(
          '<tr><td>${_escapeHtml(line.productName)}</td><td>${line.sacks}</td>'
          '<td>${line.dozens}</td><td>${line.pieces}</td>'
          '<td>${AppFormatters.formatNumber(line.unitPrice)}</td>'
          '<td>${AppFormatters.formatNumber(line.total)}</td></tr>',
        );
      }
      buffer.write(
        '</tbody></table><p>الإجمالي: ${AppFormatters.formatNumber(details.invoice.grandTotal)} ج.م</p>',
      );
      for (final imagePath in ImageStorageService.decodeImagePaths(details.invoice.images)) {
        final imageFile = await ImageStorageService.resolveImageFile(imagePath);
        if (imageFile == null) continue;
        final extension = p.extension(imageFile.path).toLowerCase();
        final mimeType = switch (extension) {
          '.png' => 'image/png',
          '.webp' => 'image/webp',
          '.gif' => 'image/gif',
          _ => 'image/jpeg',
        };
        final encoded = base64Encode(await imageFile.readAsBytes());
        buffer.write(
          '<img src="data:$mimeType;base64,$encoded" alt="صورة الفاتورة" style="max-width:320px">',
        );
      }
      buffer.write('</section>');
    }
    buffer.write(
      '<div class="signatures"><span>إعداد / إدارة الحسابات ____________________</span><span>توقيع العميل / المستلم ____________________</span></div></body></html>',
    );

    final directory = await getTemporaryDirectory();
    final file = File(p.join(directory.path, 'client-account-${client.id}.html'));
    await file.writeAsString(buffer.toString(), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'كشف حساب: ${client.name}',
      ),
    );
  } catch (error) {
    messenger?.showSnackBar(SnackBar(content: Text('تعذر مشاركة كشف الحساب: $error')));
  }
}

Future<void> _printSpecialInvoice(BuildContext context, WidgetRef ref, int invoiceId) async {
  final repository = ref.read(inventorySalesRepositoryProvider);
  final details = await repository.getSpecialInvoiceDetails(invoiceId);
  if (!context.mounted) return;
  final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
  final invoice = details.invoice;
  await PdfExportService.showPrintPreviewPage(
    context,
    report: PrintableReportData(
      factoryName: factoryName,
      title: 'فاتورة مبيعات خاصة #${invoice.id}',
      subtitle: 'العميل: ${details.client.name} | التاريخ: ${invoice.saleDate}',
      summaryCards: [
        (label: 'إجمالي الفاتورة', value: AppFormatters.formatCurrency(invoice.grandTotal)),
      ],
      headers: const ['الصنف', 'شوالات', 'دست', 'قطع', 'سعر القطعة', 'الإجمالي'],
      rows: details.lines
          .map(
            (line) => [
              line.productName,
              '${line.sacks}',
              '${line.dozens}',
              '${line.pieces}',
              AppFormatters.formatNumber(line.unitPrice),
              AppFormatters.formatNumber(line.total),
            ],
          )
          .toList(),
    ),
  );
}
