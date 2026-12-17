import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../../domain/logic/invoice_calculator.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/enterprise_data_table.dart';

class SpecialInvoiceEditorPage extends ConsumerStatefulWidget {
  const SpecialInvoiceEditorPage({
    super.key,
    required this.clients,
    this.existingInvoiceId,
  });

  final List<SpecialClientRecord> clients;
  final int? existingInvoiceId;

  @override
  ConsumerState<SpecialInvoiceEditorPage> createState() => _SpecialInvoiceEditorPageState();
}

class _SpecialInvoiceLineDraft {
  _SpecialInvoiceLineDraft({
    String name = '',
    String code = '',
    int sacks = 0,
    int dozens = 0,
    int pieces = 0,
    double price = 0,
    this.priceId,
  }) : name = TextEditingController(text: name),
       code = TextEditingController(text: code),
       sacks = TextEditingController(text: sacks == 0 ? '' : '$sacks'),
       dozens = TextEditingController(text: dozens == 0 ? '' : '$dozens'),
       pieces = TextEditingController(text: pieces == 0 ? '' : '$pieces'),
       price = TextEditingController(text: price == 0 ? '' : AppFormatters.formatNumber(price));

  final TextEditingController name;
  final TextEditingController code;
  final TextEditingController sacks;
  final TextEditingController dozens;
  final TextEditingController pieces;
  final TextEditingController price;
  int? priceId;

  int get sackCount => AppFormatters.parseInt(sacks.text) ?? 0;
  int get dozenCount => AppFormatters.parseInt(dozens.text) ?? 0;
  int get pieceCount => AppFormatters.parseInt(pieces.text) ?? 0;
  double get unitPrice => AppFormatters.parseNumber(price.text) ?? 0;

  ComputedInvoiceLine get computed => InvoiceCalculator.computeLine(
    sacks: sackCount,
    sackDozens: dozenCount,
    pieces: pieceCount,
    unitPrice: unitPrice,
  );

  InvoiceLineInput toInput() => InvoiceLineInput(
    priceId: priceId,
    productName: name.text.trim(),
    productCode: code.text.trim(),
    sacks: sackCount,
    sackDozens: dozenCount,
    pieces: pieceCount,
    unitPrice: unitPrice,
  );

  void dispose() {
    name.dispose();
    code.dispose();
    sacks.dispose();
    dozens.dispose();
    pieces.dispose();
    price.dispose();
  }
}

class _SpecialInvoiceEditorPageState extends ConsumerState<SpecialInvoiceEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _discount = TextEditingController();
  final _discountNote = TextEditingController();
  final _additionalAmount = TextEditingController();
  final _additionalNote = TextEditingController();
  final List<_SpecialInvoiceLineDraft> _lines = [];

  int? _clientId;
  DateTime _saleDate = DateTime.now();
  String? _imagesJson;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;

  bool get _isEdit => widget.existingInvoiceId != null;

  @override
  void initState() {
    super.initState();
    _clientId = widget.clients.isEmpty ? null : widget.clients.first.id;
    _lines.add(_SpecialInvoiceLineDraft());
    if (_isEdit) Future<void>.microtask(_loadExistingInvoice);
  }

  Future<void> _loadExistingInvoice() async {
    setState(() => _isLoading = true);
    try {
      final details = await ref
          .read(inventorySalesRepositoryProvider)
          .getSpecialInvoiceDetails(widget.existingInvoiceId!);
      if (!mounted) return;
      for (final line in _lines) {
        line.dispose();
      }
      _lines
        ..clear()
        ..addAll(
          details.lines.map(
            (line) => _SpecialInvoiceLineDraft(
              name: line.productName,
              code: line.productCode ?? '',
              sacks: line.sacks,
              dozens: line.dozens,
              pieces: line.pieces,
              price: line.unitPrice,
              priceId: line.priceId,
            ),
          ),
        );
      if (_lines.isEmpty) _lines.add(_SpecialInvoiceLineDraft());
      _clientId = details.invoice.clientId;
      _saleDate = DateTime.tryParse(details.invoice.saleDate) ?? DateTime.now();
      _imagesJson = details.invoice.images;
      _discount.text = AppFormatters.formatNumber(details.invoice.discountAmount);
      _discountNote.text = details.invoice.discountNote ?? '';
      _additionalAmount.text = AppFormatters.formatNumber(details.invoice.additionalAmount);
      _additionalNote.text = details.invoice.additionalAmountNote ?? '';
    } catch (error) {
      if (mounted) showAppToast(context, message: 'تعذر تحميل الفاتورة: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _discount.dispose();
    _discountNote.dispose();
    _additionalAmount.dispose();
    _additionalNote.dispose();
    super.dispose();
  }

  double get _subtotal => _lines.fold<double>(0, (total, line) => total + line.computed.lineTotal);

  double get _discountValue => AppFormatters.parseNumber(_discount.text) ?? 0;
  double get _additionalValue => AppFormatters.parseNumber(_additionalAmount.text) ?? 0;

  double get _grandTotal => InvoiceCalculator.calculateGrandTotal(
    subtotal: _subtotal,
    discountAmount: _discountValue,
    additionalAmount: _additionalValue,
  );

  Future<void> _pickSaleDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _saleDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (selected == null) return;
    setState(() {
      _saleDate = selected;
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _resolvePrice(_SpecialInvoiceLineDraft line) async {
    if (_clientId == null) return;
    final matched = await ref
        .read(inventorySalesRepositoryProvider)
        .resolveSpecialPrice(
          clientId: _clientId!,
          productName: line.name.text,
          productCode: line.code.text,
        );
    if (!mounted) return;
    if (matched == null) {
      showAppToast(
        context,
        message: 'يرجى اختيار الصنف وتحديد سعره من كشف الأسعار.',
        isError: true,
      );
      return;
    }
    setState(() {
      line.priceId = matched.id;
      line.name.text = matched.itemName;
      line.code.text = matched.productCode ?? line.code.text;
      line.price.text = AppFormatters.formatNumber(matched.pricePerUnit);
      _hasUnsavedChanges = true;
    });
  }

  void _addLine() {
    setState(() {
      _lines.add(_SpecialInvoiceLineDraft());
      _hasUnsavedChanges = true;
    });
  }

  void _removeLine(int index) {
    if (_lines.length <= 1) return;
    setState(() {
      _lines.removeAt(index).dispose();
      _hasUnsavedChanges = true;
    });
  }

  String? _validateLine(_SpecialInvoiceLineDraft line) {
    if (line.name.text.trim().isEmpty || line.priceId == null) {
      return 'يرجى اختيار الصنف وتحديد سعره من كشف الأسعار.';
    }
    return InvoiceCalculator.validatePackaging(
      sacks: line.sackCount,
      sackDozens: line.dozenCount,
      pieces: line.pieceCount,
    );
  }

  Future<void> _submit() async {
    if (_clientId == null) {
      showAppToast(context, message: 'العميل غير موجود.', isError: true);
      return;
    }
    final formIsValid = _formKey.currentState?.validate() ?? false;
    final lineErrors = _lines.map(_validateLine).whereType<String>().toList();
    if (!formIsValid || lineErrors.isNotEmpty) {
      showAppToast(
        context,
        message: lineErrors.firstOrNull ?? 'يرجى مراجعة بيانات الفاتورة.',
        isError: true,
      );
      return;
    }
    if (_discountValue < 0 || _additionalValue < 0) {
      showAppToast(context, message: 'الخصم والإضافات لا يمكن أن تكون سالبة.', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(inventorySalesRepositoryProvider)
          .saveSpecialInvoice(
            existingId: widget.existingInvoiceId,
            clientId: _clientId!,
            saleDate: AppFormatters.formatDate(_saleDate),
            discountAmount: _discountValue,
            discountNote: _discountNote.text,
            additionalAmount: _additionalValue,
            additionalAmountNote: _additionalNote.text,
            imagesJson: _imagesJson,
            lines: _lines.map((line) => line.toInput()).toList(),
          );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _hasUnsavedChanges = false;
      });
      popFormWithToast(
        context,
        message: _isEdit
            ? 'تم تحديث الفاتورة وإعادة احتساب رصيد كشف الحساب تلقائياً'
            : 'تم حفظ الفاتورة الخاصة وترحيلها لحساب العميل',
      );
    } catch (error) {
      if (mounted) showAppToast(context, message: error.toString(), isError: true);
    } finally {
      if (mounted && _isSaving) setState(() => _isSaving = false);
    }
  }

  Future<void> _printExistingInvoice() async {
    if (widget.existingInvoiceId == null) return;
    final details = await ref
        .read(inventorySalesRepositoryProvider)
        .getSpecialInvoiceDetails(widget.existingInvoiceId!);
    if (!mounted) return;
    final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: factoryName,
        title: 'فاتورة مبيعات خاصة #${details.invoice.id}',
        subtitle: 'العميل: ${details.client.name} | التاريخ: ${details.invoice.saleDate}',
        summaryCards: [
          (
            label: 'الإجمالي الصافي للفاتورة الخاصة',
            value: AppFormatters.formatCurrency(details.invoice.grandTotal),
          ),
        ],
        headers: const ['الصنف', 'شكاير', 'دست/شكارة', 'قطع مفردة', 'سعر القطعة', 'إجمالي الصنف'],
        rows: details.lines
            .map(
              (line) => [
                line.productName,
                '${line.sacks}',
                '${line.sackDozens}',
                '${line.pieces}',
                AppFormatters.formatNumber(line.unitPrice),
                AppFormatters.formatNumber(line.total),
              ],
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(inventorySalesRepositoryProvider);
    final subtotal = _subtotal;
    final grandTotal = _grandTotal;

    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return FormPageScaffold(
      title: _isEdit
          ? 'تعديل فاتورة خاصة #${widget.existingInvoiceId}'
          : 'فاتورة خاصة: ${_selectedClientName}',
      formKey: _formKey,
      isSaving: _isSaving,
      hasUnsavedChanges: _hasUnsavedChanges,
      saveLabel: _isEdit ? 'حفظ تعديلات الفاتورة' : 'حفظ وإصدار الفاتورة وترحيلها للحساب',
      onSave: _submit,
      headerActions: _isEdit
          ? [
              IconButton(
                tooltip: 'معاينة وطباعة',
                onPressed: _printExistingInvoice,
                icon: const Icon(Icons.print_outlined),
              ),
            ]
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInvoiceHeader(repo),
          const SizedBox(height: AppSpacing.md),
          SectionHeader(
            title: 'بنود ومنتجات الفاتورة الخاصة',
            trailing: IconButton(
              tooltip: 'إضافة صنف جديد',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: _addLine,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var index = 0; index < _lines.length; index++) ...[
            _buildLineCard(index, repo),
            const SizedBox(height: AppSpacing.sm),
          ],
          OutlinedButton.icon(
            onPressed: _addLine,
            icon: const Icon(Icons.add),
            label: const Text('إضافة صنف آخر للفاتورة'),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildTotalsSection(subtotal, grandTotal),
        ],
      ),
    );
  }

  String get _selectedClientName =>
      widget.clients
          .where((client) => client.id == _clientId)
          .map((client) => client.name)
          .firstOrNull ??
      '';

  Widget _buildInvoiceHeader(InventorySalesRepository repo) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'بيانات الفاتورة والعميل الأساسية'),
          const SizedBox(height: AppSpacing.sm),
          if (_isEdit)
            Text('${_selectedClientName} | رقم الفاتورة #${widget.existingInvoiceId}')
          else
            DropdownButtonFormField<int>(
              initialValue: _clientId,
              decoration: const InputDecoration(labelText: 'العميل الخاص'),
              items: widget.clients
                  .map(
                    (client) => DropdownMenuItem(
                      value: client.id,
                      child: Text(client.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() {
                _clientId = value;
                _hasUnsavedChanges = true;
              }),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text('تاريخ إصدار الفاتورة: ${AppFormatters.formatDate(_saleDate)}'),
            trailing: TextButton(onPressed: _pickSaleDate, child: const Text('تغيير')),
          ),
        ],
      ),
    );
  }

  Widget _buildLineCard(int index, InventorySalesRepository repo) {
    final line = _lines[index];
    final totalPieces = line.computed.totalPieces;
    final lineTotal = line.computed.lineTotal;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SectionHeader(title: 'صنف ${index + 1}')),
              if (_lines.length > 1)
                IconButton(
                  tooltip: 'حذف هذا الصنف',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _removeLine(index),
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'اسم المنتج من كشف الأسعار *',
                  hint: 'اكتب اسم المنتج للبحث والمطابقة في قائمة الأسعار',
                  controller: line.name,
                  onChanged: (_) => setState(() {
                    line.priceId = null;
                    _hasUnsavedChanges = true;
                  }),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SizedBox(
                width: 140,
                child: AppTextField(
                  label: 'كود المنتج',
                  hint: 'كود الصنف',
                  controller: line.code,
                  onChanged: (_) => setState(() => _hasUnsavedChanges = true),
                ),
              ),
              IconButton(
                tooltip: 'جلب السعر من كتالوج العميل',
                icon: const Icon(Icons.price_check),
                onPressed: () => _resolvePrice(line),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _lineNumberField('دست في الشكارة', line.dozens, (value) => _changed(line)),
              _lineNumberField('عدد الشكاير', line.sacks, (value) => _changed(line)),
              _lineNumberField('قطع إضافية', line.pieces, (value) => _changed(line)),
              SizedBox(
                width: 150,
                child: AppNumberField(
                  label: 'سعر الوحدة',
                  hint: '0.00',
                  controller: line.price,
                  allowDecimal: true,
                  enabled: line.priceId == null,
                  onChanged: (_) => setState(() => _hasUnsavedChanges = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'إجمالي القطع: $totalPieces | إجمالي الصنف: ${AppFormatters.formatCurrency(lineTotal)}',
          ),
        ],
      ),
    );
  }

  Widget _lineNumberField(
    String label,
    TextEditingController controller,
    ValueChanged<String> onChanged,
  ) {
    return SizedBox(
      width: 140,
      child: AppNumberField(
        label: label,
        hint: '0',
        allowDecimal: false,
        controller: controller,
        onChanged: onChanged,
      ),
    );
  }

  void _changed(_SpecialInvoiceLineDraft line) => setState(() => _hasUnsavedChanges = true);

  Widget _buildTotalsSection(double subtotal, double grandTotal) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'التسوية والخصومات والإجمالي النهائي'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _amountField(
                'قيمة الخصم (ج.م)',
                _discount,
                onChanged: () => setState(() => _hasUnsavedChanges = true),
              ),
              _amountField(
                'إضافة أموال (ج.م)',
                _additionalAmount,
                onChanged: () => setState(() => _hasUnsavedChanges = true),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'سبب / ملاحظات الخصم',
            controller: _discountNote,
            onChanged: (_) => setState(() => _hasUnsavedChanges = true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'سبب / ملاحظات الإضافة',
            controller: _additionalNote,
            onChanged: (_) => setState(() => _hasUnsavedChanges = true),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'الإجمالي الصافي للفاتورة الخاصة: ${AppFormatters.formatCurrency(grandTotal)} جنيه مصري',
          ),
          Text('سيتم تحديث رصيد كشف حساب العميل تلقائياً بهذا المبلغ'),
        ],
      ),
    );
  }

  Widget _amountField(
    String label,
    TextEditingController controller, {
    required VoidCallback onChanged,
  }) {
    return SizedBox(
      width: 220,
      child: AppNumberField(
        label: label,
        hint: '0.00',
        controller: controller,
        allowDecimal: true,
        suffixText: 'ج.م',
        onChanged: (_) => onChanged(),
        validator: (value) {
          final amount = AppFormatters.parseNumber(value ?? '') ?? 0;
          return amount < 0 ? 'القيمة لا يمكن أن تكون سالبة.' : null;
        },
      ),
    );
  }
}
