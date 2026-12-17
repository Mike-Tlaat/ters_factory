import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';
import 'factory_detail_forms.dart';

class FactoryOperationSummaryScreen extends ConsumerStatefulWidget {
  const FactoryOperationSummaryScreen({
    super.key,
    required this.factoryId,
    required this.operation,
    required this.startDate,
    required this.endDate,
  });

  final int factoryId;
  final String operation;
  final DateTime startDate;
  final DateTime endDate;

  @override
  ConsumerState<FactoryOperationSummaryScreen> createState() =>
      _FactoryOperationSummaryScreenState();
}

class _FactoryOperationSummaryScreenState extends ConsumerState<FactoryOperationSummaryScreen> {
  late DateTime _start;
  late DateTime _end;
  String _search = '';

  bool get _isOutputs => widget.operation == 'outputs';

  @override
  void initState() {
    super.initState();
    _start = widget.startDate;
    _end = widget.endDate;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final repository = ref.watch(manufacturingRepositoryProvider);
    final title = _isOutputs ? 'كشف خروج وسُلف' : 'كشف رجوع ومحاسبة';
    final start = AppFormatters.formatDate(_start);
    final end = AppFormatters.formatDate(_end);

    return FutureBuilder<FactoryLedgerSnapshot>(
      future: repository.getFactoryLedger(widget.factoryId, start: _start, end: _end),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: Center(child: Text(snapshot.error.toString().replaceFirst('Bad state: ', ''))),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data!;
        final outputs = data.outputs.where((row) => row.itemName.contains(_search)).toList();
        final returns = data.returns.where((row) => row.itemName.contains(_search)).toList();
        final outputQuantity = data.outputs.fold<double>(
          0,
          (total, row) => total + row.quantity,
        );
        final returnsValue = data.returnsTotalValue;
        final cashAdvances = data.advances
            .where((advance) => advance.type == 'cash')
            .fold<double>(0, (total, advance) => total + (advance.cashAmount ?? 0));
        final threadAdvances = data.advances
            .where((advance) => advance.type == 'thread')
            .fold<double>(
              0,
              (total, advance) =>
                  total + (advance.threadQuantity ?? 0) * (advance.threadPricePerKg ?? 0),
            );

        return Scaffold(
          appBar: AppBar(
            title: Text('$title: ${data.factory.name}'),
            actions: [
              IconButton(
                tooltip: 'طباعة الكشف',
                icon: const Icon(Icons.print_outlined),
                onPressed: () => _printReport(data, data.outputs, data.returns, start, end),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateRangeBar(
                  startDate: _start,
                  endDate: _end,
                  onRangeChanged: (start, end) => setState(() {
                    _start = start;
                    _end = end;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('الفترة من $start إلى $end', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                if (_isOutputs)
                  _buildOutputSummary(
                    context,
                    outputs,
                    outputQuantity,
                    data,
                    cashAdvances,
                    threadAdvances,
                    repository,
                  )
                else
                  _buildReturnSummary(
                    context,
                    returns,
                    returnsValue,
                    data,
                    cashAdvances,
                    threadAdvances,
                    repository,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOutputSummary(
    BuildContext context,
    List<FactoryOutputRecord> outputs,
    double totalQuantity,
    FactoryLedgerSnapshot data,
    double cashAdvances,
    double threadAdvances,
    ManufacturingRepository repository,
  ) {
    final notes = data.notes.where((note) {
      final date = note.date.length >= 10 ? note.date.substring(0, 10) : note.date;
      return (date.isEmpty ||
          (date.compareTo(AppFormatters.formatDate(_start)) >= 0 &&
              date.compareTo(AppFormatters.formatDate(_end)) <= 0));
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            KpiCard(
              title: 'إجمالي القطع الخارجة',
              value: '${AppFormatters.formatNumber(totalQuantity)} قطعة',
              icon: Icons.inventory_2_outlined,
              accentColor: Theme.of(context).colorScheme.primary,
            ),
            KpiCard(
              title: 'عدد عمليات الخروج',
              value: '${data.outputs.length} عملية',
              icon: Icons.list_alt,
              accentColor: Colors.blue,
            ),
            KpiCard(
              title: 'عدد السُلف المسجلة',
              value: '${data.advances.length} سُلفة',
              icon: Icons.payments_outlined,
              accentColor: Colors.orange,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          onChanged: (value) => setState(() => _search = value.trim()),
          decoration: const InputDecoration(
            hintText: 'ابحث عن الصنف في الجدول...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (notes.isNotEmpty) ...[
          Text('الملاحظات المسجلة', style: Theme.of(context).textTheme.titleLarge),
          EnterpriseDataTable<FactoryNoteRecord>(
            items: notes,
            columns: [
              EnterpriseColumn(label: '#', cellBuilder: (_, row) => Text('${row.id}')),
              EnterpriseColumn(label: 'الملاحظة', cellBuilder: (_, row) => Text(row.note)),
              EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text('سجل الخروج التفصيلي', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryOutputRecord>(
          items: outputs,
          emptyMessage: 'لا توجد عمليات خروج في الفترة المحددة',
          columns: [
            EnterpriseColumn(label: 'اسم الصنف', cellBuilder: (_, row) => Text(row.itemName)),
            EnterpriseColumn(
              label: 'العدد',
              cellBuilder: (_, row) => Text(AppFormatters.formatNumber(row.quantity.toDouble())),
            ),
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'الصورة',
              cellBuilder: (_, row) => _OutputImage(imagePath: row.image),
            ),
            EnterpriseColumn(
              label: 'خامات',
              cellBuilder: (_, row) => Text(row.materialType ?? '-'),
            ),
            EnterpriseColumn(
              label: 'وحدة الخامة',
              cellBuilder: (_, row) => Text(row.materialUnit ?? '-'),
            ),
            EnterpriseColumn(
              label: 'عدد الخامات',
              cellBuilder: (_, row) => Text(
                row.materialQuantity == null
                    ? '-'
                    : AppFormatters.formatNumber(row.materialQuantity!),
              ),
            ),
            EnterpriseColumn(
              label: 'تاريخ الخامات',
              cellBuilder: (_, row) => Text(row.materialDate ?? '-'),
            ),
            EnterpriseColumn(
              label: 'الإجراءات',
              cellBuilder: (context, row) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'تعديل',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => FactoryOutputFormPage(
                          factoryId: data.factory.id,
                          existing: row,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final confirmed = await showConfirmActionDialog(
                        context,
                        title: 'حذف حركة خروج',
                        message: 'هل أنت متأكد من حذف هذا السجل؟',
                        isDanger: true,
                      );
                      if (confirmed) await repository.deleteFactoryOutput(row.id);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('السُلف', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryAdvanceRecord>(
          items: data.advances,
          columns: [
            EnterpriseColumn(
              label: 'النوع',
              cellBuilder: (_, row) =>
                  Text(row.type == 'cash' ? 'نقدي' : (row.threadColor ?? 'خيط')),
            ),
            EnterpriseColumn(
              label: 'القيمة',
              cellBuilder: (_, row) => Text(
                AppFormatters.formatCurrency(
                  row.type == 'cash'
                      ? (row.cashAmount ?? 0)
                      : (row.threadQuantity ?? 0) * (row.threadPricePerKg ?? 0),
                ),
              ),
            ),
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'الإجراءات',
              cellBuilder: (context, row) => IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final confirmed = await showConfirmActionDialog(
                    context,
                    title: 'حذف سلفة',
                    message: 'هل أنت متأكد من حذف هذه السلفة؟',
                    isDanger: true,
                  );
                  if (confirmed) await repository.deleteFactoryAdvance(row.id);
                },
              ),
            ),
          ],
        ),
        _NetAdvanceSummary(cash: cashAdvances, thread: threadAdvances),
      ],
    );
  }

  Widget _buildReturnSummary(
    BuildContext context,
    List<FactoryReturnRecord> returns,
    double returnsValue,
    FactoryLedgerSnapshot data,
    double cashAdvances,
    double threadAdvances,
    ManufacturingRepository repository,
  ) {
    final start = AppFormatters.formatDate(_start);
    final end = AppFormatters.formatDate(_end);
    final notes = data.notes.where((note) {
      final date = note.date.length >= 10 ? note.date.substring(0, 10) : note.date;
      return date.isEmpty || (date.compareTo(start) >= 0 && date.compareTo(end) <= 0);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            KpiCard(
              title: 'إجمالي الرجوع',
              value: AppFormatters.formatCurrency(returnsValue),
              icon: Icons.assignment_return_outlined,
              accentColor: Theme.of(context).colorScheme.primary,
            ),
            KpiCard(
              title: 'سُلف نقدية',
              value: AppFormatters.formatCurrency(cashAdvances),
              icon: Icons.payments_outlined,
              accentColor: Colors.orange,
            ),
            KpiCard(
              title: 'سُلف خيط وأستك',
              value: AppFormatters.formatCurrency(threadAdvances),
              icon: Icons.line_weight,
              accentColor: Colors.blue,
            ),
            KpiCard(
              title: 'الخصومات (-)',
              value: AppFormatters.formatCurrency(data.discountsTotal),
              icon: Icons.money_off,
              accentColor: Theme.of(context).colorScheme.error,
            ),
            KpiCard(
              title: 'المكافآت (+)',
              value: AppFormatters.formatCurrency(data.rewardsTotal),
              icon: Icons.emoji_events_outlined,
              accentColor: Colors.green,
            ),
            KpiCard(
              title: 'صافي المستحق للمصنع',
              value: AppFormatters.formatCurrency(data.netPayable),
              icon: Icons.account_balance_wallet_outlined,
              accentColor: Colors.green,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          onChanged: (value) => setState(() => _search = value.trim()),
          decoration: const InputDecoration(
            hintText: 'ابحث عن الصنف في الجدول...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('تفاصيل تشغيلات الرجوع', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryReturnRecord>(
          items: returns,
          emptyMessage: 'لا توجد تشغيلات رجوع في الفترة المحددة',
          columns: [
            EnterpriseColumn(label: '#', cellBuilder: (_, row) => Text('${row.id}')),
            EnterpriseColumn(label: 'اسم الصنف', cellBuilder: (_, row) => Text(row.itemName)),
            EnterpriseColumn(label: 'العدد', cellBuilder: (_, row) => Text('${row.quantity}')),
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'سعر القطعة',
              cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.pricePerUnit)),
            ),
            EnterpriseColumn(
              label: 'الإجمالي',
              cellBuilder: (_, row) => Text(
                AppFormatters.formatCurrency(row.quantity * row.pricePerUnit),
              ),
            ),
            EnterpriseColumn(
              label: 'الإجراءات',
              cellBuilder: (context, row) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'تعديل',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => FactoryReturnFormPage(
                          factoryId: data.factory.id,
                          existing: row,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final confirmed = await showConfirmActionDialog(
                        context,
                        title: 'حذف حركة رجوع',
                        message: 'هل أنت متأكد من حذف هذا السجل؟',
                        isDanger: true,
                      );
                      if (confirmed) await repository.deleteFactoryReturn(row.id);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('السُلف والخصومات والمكافآت', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryAdvanceRecord>(
          items: data.advances,
          columns: [
            EnterpriseColumn(label: 'النوع', cellBuilder: (_, row) => Text(row.type)),
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'المبلغ',
              cellBuilder: (_, row) => Text(
                AppFormatters.formatCurrency(
                  row.type == 'cash'
                      ? (row.cashAmount ?? 0)
                      : (row.threadQuantity ?? 0) * (row.threadPricePerKg ?? 0),
                ),
              ),
            ),
          ],
        ),
        _NetAdvanceSummary(cash: cashAdvances, thread: threadAdvances),
        const SizedBox(height: AppSpacing.md),
        Text('الخصومات', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryDiscountRecord>(
          items: data.discounts,
          emptyMessage: 'لا توجد خصومات مسجلة',
          columns: [
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'المبلغ',
              cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.amount)),
            ),
            EnterpriseColumn(label: 'الملاحظات', cellBuilder: (_, row) => Text(row.notes ?? '-')),
            EnterpriseColumn(
              label: 'إجراءات',
              cellBuilder: (context, row) => IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final confirmed = await showConfirmActionDialog(
                    context,
                    title: 'حذف خصم',
                    message: 'هل أنت متأكد من حذف هذا الخصم؟',
                    isDanger: true,
                  );
                  if (confirmed) await repository.deleteFactoryDiscount(row.id);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('المكافآت', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryRewardRecord>(
          items: data.rewards,
          emptyMessage: 'لا توجد مكافآت مسجلة',
          columns: [
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'المبلغ',
              cellBuilder: (_, row) => Text(AppFormatters.formatCurrency(row.amount)),
            ),
            EnterpriseColumn(label: 'الملاحظات', cellBuilder: (_, row) => Text(row.notes ?? '-')),
            EnterpriseColumn(
              label: 'إجراءات',
              cellBuilder: (context, row) => IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final confirmed = await showConfirmActionDialog(
                    context,
                    title: 'حذف مكافأة',
                    message: 'هل أنت متأكد من حذف هذه المكافأة؟',
                    isDanger: true,
                  );
                  if (confirmed) await repository.deleteFactoryReward(row.id);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('الملاحظات المسجلة', style: Theme.of(context).textTheme.titleLarge),
        EnterpriseDataTable<FactoryNoteRecord>(
          items: notes,
          columns: [
            EnterpriseColumn(label: 'الملاحظة', cellBuilder: (_, row) => Text(row.note)),
            EnterpriseColumn(label: 'التاريخ', cellBuilder: (_, row) => Text(row.date)),
            EnterpriseColumn(
              label: 'إجراءات',
              cellBuilder: (context, row) => IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final confirmed = await showConfirmActionDialog(
                    context,
                    title: 'حذف ملاحظة',
                    message: 'هل أنت متأكد من حذف هذه الملاحظة؟',
                    isDanger: true,
                  );
                  if (confirmed) await repository.deleteFactoryNote(row.id);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _printReport(
    FactoryLedgerSnapshot data,
    List<FactoryOutputRecord> outputs,
    List<FactoryReturnRecord> returns,
    String start,
    String end,
  ) async {
    final factoryName = ref.read(settingsStreamProvider).valueOrNull?.factoryName ?? 'مصنع الملابس';
    final rows = _isOutputs
        ? outputs
              .map(
                (row) => [
                  row.itemName,
                  '${row.quantity}',
                  row.date,
                  row.materialType ?? '-',
                  row.materialUnit ?? '-',
                  row.materialQuantity == null
                      ? '-'
                      : AppFormatters.formatNumber(row.materialQuantity!),
                  row.materialDate ?? '-',
                ],
              )
              .toList()
        : returns
              .map(
                (row) => [
                  row.itemName,
                  '${row.quantity}',
                  row.date,
                  AppFormatters.formatNumber(row.pricePerUnit),
                  AppFormatters.formatNumber(row.quantity * row.pricePerUnit),
                ],
              )
              .toList();
    await PdfExportService.showPrintPreviewPage(
      context,
      report: PrintableReportData(
        factoryName: factoryName,
        title: _isOutputs
            ? 'كشف خروج وسُلف: ${data.factory.name}'
            : 'كشف رجوع ومحاسبة: ${data.factory.name}',
        subtitle: 'الفترة من $start إلى $end',
        summaryCards: _isOutputs
            ? [
                (
                  label: 'إجمالي القطع الخارجة',
                  value: AppFormatters.formatNumber(
                    outputs.fold<int>(0, (sum, row) => sum + row.quantity).toDouble(),
                  ),
                ),
                (label: 'عدد عمليات الخروج', value: '${outputs.length}'),
                (label: 'عدد السُلف المسجلة', value: '${data.advances.length}'),
              ]
            : [
                (
                  label: 'إجمالي الرجوع',
                  value: AppFormatters.formatCurrency(data.returnsTotalValue),
                ),
                (
                  label: 'صافي المستحق للمصنع',
                  value: AppFormatters.formatCurrency(data.netPayable),
                ),
              ],
        headers: _isOutputs
            ? const [
                'اسم الصنف',
                'العدد',
                'التاريخ',
                'خامات',
                'وحدة الخامة',
                'عدد الخامات',
                'تاريخ الخامات',
              ]
            : const ['اسم الصنف', 'العدد', 'التاريخ', 'سعر القطعة', 'الإجمالي'],
        rows: rows,
      ),
    );
  }
}

class _OutputImage extends StatelessWidget {
  const _OutputImage({required this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    if (imagePath == null || imagePath!.isEmpty) return const Text('-');
    return FutureBuilder<File?>(
      future: ImageStorageService.resolveImageFile(imagePath),
      builder: (context, snapshot) => snapshot.data == null
          ? const Text('-')
          : Image.file(snapshot.data!, width: 52, height: 48, fit: BoxFit.cover),
    );
  }
}

class _NetAdvanceSummary extends StatelessWidget {
  const _NetAdvanceSummary({required this.cash, required this.thread});

  final double cash;
  final double thread;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        Text('سُلف نقدية: ${AppFormatters.formatCurrency(cash)}'),
        Text('سُلف خيط وأستك: ${AppFormatters.formatCurrency(thread)}'),
      ],
    );
  }
}
