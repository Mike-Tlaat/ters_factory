import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/pdf_export_service.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/kpi_card.dart';

typedef OverallSummaryData = ({
  double totalReturns,
  double totalRewards,
  double totalAdvances,
  double totalDiscounts,
  double nonCashWalletExpenses,
  double factoriesNetTotal,
  double totalNet,
});

class OverallSummaryFormPage extends ConsumerStatefulWidget {
  const OverallSummaryFormPage({super.key});

  @override
  ConsumerState<OverallSummaryFormPage> createState() => _OverallSummaryFormPageState();
}

class _OverallSummaryFormPageState extends ConsumerState<OverallSummaryFormPage> {
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickDate({required bool start}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: start ? _startDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (selected == null) return;
    setState(() {
      if (start) {
        _startDate = selected;
      } else {
        _endDate = selected;
      }
    });
  }

  void _showSummary() {
    final uri = Uri(
      path: '/reports/overall/view',
      queryParameters: {
        'summary_start_date': AppFormatters.formatDate(_startDate),
        'summary_end_date': AppFormatters.formatDate(_endDate),
      },
    );
    context.go(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsStreamProvider).valueOrNull;
    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingForWidth(MediaQuery.sizeOf(context).width),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FactoryIdentity(
            factoryName: settings?.factoryName ?? 'مصنع الملابس',
            logoPath: settings?.logo,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('الملخص الشامل للإجماليات', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              _DatePickerButton(
                label: 'من تاريخ',
                value: _startDate,
                onPressed: () => _pickDate(start: true),
              ),
              _DatePickerButton(
                label: 'إلى تاريخ',
                value: _endDate,
                onPressed: () => _pickDate(start: false),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: _showSummary,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('عرض الملخص في صفحة منفصلة'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatePickerButton extends StatelessWidget {
  const _DatePickerButton({required this.label, required this.value, required this.onPressed});

  final String label;
  final DateTime value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text('$label: ${AppFormatters.formatDate(value)}'),
      ),
    );
  }
}

class OverallSummaryViewPage extends ConsumerStatefulWidget {
  const OverallSummaryViewPage({super.key, required this.startDate, required this.endDate});

  final DateTime startDate;
  final DateTime endDate;

  @override
  ConsumerState<OverallSummaryViewPage> createState() => _OverallSummaryViewPageState();
}

class _OverallSummaryViewPageState extends ConsumerState<OverallSummaryViewPage> {
  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final treasury = ref.watch(treasuryRepositoryProvider);
    final endOfDay = DateTime(
      widget.endDate.year,
      widget.endDate.month,
      widget.endDate.day,
      23,
      59,
      59,
    );

    return FutureBuilder<OverallSummaryData>(
      future: treasury.getOverallSummary(start: widget.startDate, end: endOfDay),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(message: 'خطأ في جلب البيانات: ${snapshot.error}');
        }
        if (!snapshot.hasData) return const LoadingView(message: 'جاري إعداد الملخص...');
        final summary = snapshot.data!;
        final settings = ref.watch(settingsStreamProvider).valueOrNull;
        final factoryName = settings?.factoryName ?? 'مصنع الملابس';
        final start = AppFormatters.formatDate(widget.startDate);
        final end = AppFormatters.formatDate(widget.endDate);

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        context.go(_summaryPrintPath(widget.startDate, widget.endDate)),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('تقرير الطباعة الرسمي'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _quickPrint(summary, factoryName, start, end),
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('طباعة سريعة'),
                  ),
                  TextButton.icon(
                    onPressed: () => context.go('/reports/overall'),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('رجوع للاختيار'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _FactoryIdentity(factoryName: factoryName, logoPath: settings?.logo),
              const SizedBox(height: AppSpacing.sm),
              Text('الملخص الشامل للإجماليات', style: Theme.of(context).textTheme.headlineSmall),
              Text('الفترة من $start إلى $end'),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 740 ? 3 : 1;
                  final width = (constraints.maxWidth - (AppSpacing.md * (columns - 1))) / columns;
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      SizedBox(
                        width: width,
                        child: KpiCard(
                          title: 'صافي المصانع',
                          value: AppFormatters.formatCurrency(summary.factoriesNetTotal),
                          icon: Icons.factory_outlined,
                          accentColor: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: KpiCard(
                          title: 'إجمالي المصروفات اليومية (-)',
                          value: AppFormatters.formatCurrency(summary.nonCashWalletExpenses),
                          icon: Icons.shopping_cart_outlined,
                          accentColor: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: KpiCard(
                          title: 'الإجمالي الكلي',
                          value: AppFormatters.formatCurrency(summary.totalNet),
                          icon: Icons.account_balance_outlined,
                          accentColor: Colors.green,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('كشف البيانات المالي', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.sm),
                      _FinancialRow(
                        label: 'البند',
                        value: 'المبلغ (جنيه)',
                        isHeader: true,
                      ),
                      _FinancialRow(
                        label: 'صافي مستحقات المصانع',
                        value: AppFormatters.formatCurrency(summary.factoriesNetTotal),
                      ),
                      _FinancialRow(
                        label: 'إجمالي المصروفات اليومية',
                        value: AppFormatters.formatCurrency(summary.nonCashWalletExpenses),
                      ),
                      _FinancialRow(
                        label: 'الإجمالي الكلي',
                        value: AppFormatters.formatCurrency(summary.totalNet),
                        isTotal: true,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Center(
                        child: Text(
                          'اللهم زد وبارك ووسع بحلالك',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _quickPrint(
    OverallSummaryData summary,
    String factoryName,
    String start,
    String end,
  ) async {
    final settings = ref.read(settingsStreamProvider).valueOrNull;
    final report = _summaryReport(
      factoryName: factoryName,
      title: 'الملخص الشامل للإجماليات',
      start: start,
      end: end,
      factoriesNet: summary.factoriesNetTotal,
      expenses: summary.nonCashWalletExpenses,
      total: summary.totalNet,
      logoBytes: await _readLogoBytes(settings?.logo),
    );
    await Printing.layoutPdf(onLayout: (_) => PdfExportService.buildReportPdf(report));
  }
}

class OverallSummaryPrintPage extends ConsumerWidget {
  const OverallSummaryPrintPage({super.key, required this.startDate, required this.endDate});

  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(databaseProvider);
    final treasury = ref.watch(treasuryRepositoryProvider);
    final settings = ref.watch(settingsStreamProvider).valueOrNull;
    final endOfDay = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    return Scaffold(
      appBar: AppBar(title: const Text('تقرير الطباعة الرسمي')),
      body: FutureBuilder<OverallSummaryData>(
        future: treasury.getOverallSummary(start: startDate, end: endOfDay),
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return ErrorView(message: 'خطأ في جلب البيانات: ${snapshot.error}');
          if (!snapshot.hasData) return const LoadingView(message: 'جاري إعداد التقرير...');
          final summary = snapshot.data!;
          return FutureBuilder<Uint8List?>(
            future: _readLogoBytes(settings?.logo),
            builder: (context, logoSnapshot) {
              final report = _summaryReport(
                factoryName: settings?.factoryName ?? 'مصنع الملابس',
                title: 'الملخص الشامل للإجماليات والمصروفات',
                start: AppFormatters.formatDate(startDate),
                end: AppFormatters.formatDate(endDate),
                factoriesNet: summary.factoriesNetTotal,
                expenses: summary.nonCashWalletExpenses,
                total: summary.totalNet,
                logoBytes: logoSnapshot.data,
                official: true,
              );
              return PdfPreview(
                allowSharing: true,
                allowPrinting: true,
                canChangeOrientation: false,
                canChangePageFormat: false,
                build: (_) => PdfExportService.buildReportPdf(report),
              );
            },
          );
        },
      ),
    );
  }
}

class _FactoryIdentity extends StatelessWidget {
  const _FactoryIdentity({required this.factoryName, required this.logoPath});

  final String factoryName;
  final String? logoPath;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: ImageStorageService.resolveImageFile(logoPath),
      builder: (context, snapshot) => Column(
        children: [
          if (snapshot.data != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Image.file(snapshot.data!, height: 72, fit: BoxFit.contain),
            ),
          Text(
            factoryName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ],
      ),
    );
  }
}

class _FinancialRow extends StatelessWidget {
  const _FinancialRow({
    required this.label,
    required this.value,
    this.isHeader = false,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isHeader;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontWeight: isHeader || isTotal ? FontWeight.bold : FontWeight.normal,
      color: isTotal ? Colors.green : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, textAlign: TextAlign.end, style: style),
        ],
      ),
    );
  }
}

String _summaryPrintPath(DateTime startDate, DateTime endDate) {
  return Uri(
    path: '/reports/overall/print',
    queryParameters: {
      'summary_start_date': AppFormatters.formatDate(startDate),
      'summary_end_date': AppFormatters.formatDate(endDate),
    },
  ).toString();
}

Future<Uint8List?> _readLogoBytes(String? logoPath) async {
  final file = await ImageStorageService.resolveImageFile(logoPath);
  if (file == null) return null;
  return file.readAsBytes();
}

PrintableReportData _summaryReport({
  required String factoryName,
  required String title,
  required String start,
  required String end,
  required double factoriesNet,
  required double expenses,
  required double total,
  Uint8List? logoBytes,
  bool official = false,
}) {
  return PrintableReportData(
    factoryName: factoryName,
    title: title,
    subtitle: official
        ? 'الفترة: من $start إلى $end | تاريخ الإصدار: ${AppFormatters.formatDate(DateTime.now())}'
        : 'الفترة من $start إلى $end',
    summaryCards: [
      (label: 'صافي حسابات المصانع', value: AppFormatters.formatCurrency(factoriesNet)),
      (label: 'إجمالي المصروفات اليومية', value: AppFormatters.formatCurrency(expenses)),
      (label: 'الإجمالي الكلي العام', value: AppFormatters.formatCurrency(total)),
    ],
    headers: const ['البيان المالي', 'المبلغ (جنيه مصري)'],
    rows: [
      [
        'صافي مستحقات المصانع (الرجوع والمكافآت - السلف والخصومات)',
        AppFormatters.formatCurrency(factoriesNet),
      ],
      ['إجمالي المصروفات والمنصرفات اليومية التشغيلية', AppFormatters.formatCurrency(expenses)],
      ['الإجمالي الكلي المجمع', AppFormatters.formatCurrency(total)],
    ],
    logoBytes: logoBytes,
    footerNote: 'اللهم زد وبارك ووسع بحلالك',
    signatureLabels: official
        ? const ['إعداد المحاسب', 'المراجع المالي', 'اعتماد المدير العام']
        : const [],
  );
}
