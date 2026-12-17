import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/logic/formatters.dart';
import 'arabic_pdf_shaper.dart';

/// Structured tabular report payload passed to [PdfExportService].
class PrintableReportData {
  const PrintableReportData({
    required this.factoryName,
    required this.title,
    this.subtitle,
    this.headers = const [],
    this.rows = const [],
    this.summaryCards = const [],
    this.footerNote,
    this.logoBytes,
    this.signatureLabels = const [],
    this.landscape = false,
  });

  final String factoryName;
  final String title;
  final String? subtitle;
  final List<String> headers;
  final List<List<String>> rows;
  final List<({String label, String value})> summaryCards;
  final String? footerNote;
  final Uint8List? logoBytes;
  final List<String> signatureLabels;
  final bool landscape;
}

/// Generates high-contrast RTL Arabic PDF documents using embedded `Cairo` fonts
/// and opens print preview / PDF save / share dialogs on Windows & Android.
class PdfExportService {
  const PdfExportService._();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;
  static pw.MemoryImage? _logoImage;

  static Future<({pw.Font regular, pw.Font bold})> _ensureAssetsLoaded() async {
    final reg = _regularFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Cairo-Regular.ttf'),
    );
    final bold = _boldFont ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    if (_logoImage == null) {
      try {
        final bytes = await rootBundle.load('assets/images/logo.png');
        _logoImage = pw.MemoryImage(bytes.buffer.asUint8List());
      } catch (_) {
        // Logo optional fallback.
      }
    }
    return (regular: reg, bold: bold);
  }

  /// Builds PDF document bytes for a [PrintableReportData] report.
  static Future<Uint8List> buildReportPdf(PrintableReportData data) async {
    final fonts = await _ensureAssetsLoaded();
    final doc = pw.Document();
    final pageFormat = data.landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    final logo = data.logoBytes == null ? _logoImage : pw.MemoryImage(data.logoBytes!);

    String ar(String text) => ArabicPdfShaper.shapeForPdf(text);
    final todayStr = AppFormatters.formatArabicFullDate(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: fonts.regular,
          bold: fonts.bold,
        ),
        header: (ctx) => pw.Column(
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      ar('تاريخ الطباعة: $todayStr'),
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                    if (data.subtitle != null && data.subtitle!.isNotEmpty)
                      pw.Text(
                        ar(data.subtitle!),
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
                      ),
                  ],
                ),
                pw.Row(
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          ar(data.factoryName),
                          style: pw.TextStyle(
                            fontSize: 15,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#1e3a8a'),
                          ),
                        ),
                        pw.Text(
                          ar(data.title),
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                    if (logo != null) ...[
                      pw.SizedBox(width: 10),
                      pw.Image(logo, width: 42, height: 42),
                    ],
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColor.fromHex('#cbd5e1'), thickness: 1),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              ar(data.footerNote ?? data.factoryName),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              ar('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}'),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
        build: (ctx) {
          final widgets = <pw.Widget>[];

          if (data.summaryCards.isNotEmpty) {
            widgets.add(
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: pw.WrapAlignment.end,
                children: data.summaryCards.reversed
                    .map(
                      (card) => pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromHex('#f8fafc'),
                          border: pw.Border.all(color: PdfColor.fromHex('#cbd5e1')),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              ar(card.label),
                              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              ar(card.value),
                              style: pw.TextStyle(
                                fontSize: 12,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#0f172a'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            );
            widgets.add(pw.SizedBox(height: 12));
          }

          if (data.headers.isNotEmpty) {
            // Reverse column order visually so column 0 sits on the right side in RTL reading flow.
            final rtlHeaders = data.headers.reversed.map(ar).toList();
            final rtlRows = data.rows.map((row) => row.reversed.map(ar).toList()).toList();

            widgets.add(
              pw.TableHelper.fromTextArray(
                headers: rtlHeaders,
                data: rtlRows,
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9.5,
                  color: PdfColors.white,
                ),
                headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#1e3a8a')),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellAlignment: pw.Alignment.centerRight,
                headerAlignment: pw.Alignment.centerRight,
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#f8fafc')),
                border: pw.TableBorder.all(color: PdfColor.fromHex('#cbd5e1'), width: 0.6),
              ),
            );
          }

          if (data.signatureLabels.isNotEmpty) {
            widgets.add(pw.SizedBox(height: 32));
            widgets.add(
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: data.signatureLabels
                    .map(
                      (label) => pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text(ar(label), textAlign: pw.TextAlign.center),
                            pw.SizedBox(height: 36),
                            pw.Container(
                              width: 130,
                              height: 0.6,
                              color: PdfColor.fromHex('#64748b'),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  /// Opens a responsive PDF Print / Orientation / Share preview dialog.
  static Future<void> showPrintPreviewPage(
    BuildContext context, {
    required PrintableReportData report,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _PdfPreviewPage(initialReport: report),
      ),
    );
  }
}

class _PdfPreviewPage extends StatefulWidget {
  const _PdfPreviewPage({required this.initialReport});

  final PrintableReportData initialReport;

  @override
  State<_PdfPreviewPage> createState() => _PdfPreviewPageState();
}

class _PdfPreviewPageState extends State<_PdfPreviewPage> {
  late bool _landscape;

  @override
  void initState() {
    super.initState();
    _landscape = widget.initialReport.landscape;
  }

  PrintableReportData get _currentReport => PrintableReportData(
    factoryName: widget.initialReport.factoryName,
    title: widget.initialReport.title,
    subtitle: widget.initialReport.subtitle,
    headers: widget.initialReport.headers,
    rows: widget.initialReport.rows,
    summaryCards: widget.initialReport.summaryCards,
    footerNote: widget.initialReport.footerNote,
    logoBytes: widget.initialReport.logoBytes,
    signatureLabels: widget.initialReport.signatureLabels,
    landscape: _landscape,
  );

  Future<void> _sharePdf() async {
    try {
      final bytes = await PdfExportService.buildReportPdf(_currentReport);
      final dir = await getTemporaryDirectory();
      final safeName = widget.initialReport.title.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_');
      final file = File(p.join(dir.path, '$safeName.pdf'));
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: widget.initialReport.title,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر مشاركة ملف PDF: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'معاينة وطباعة: ${widget.initialReport.title}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(value: false, label: Text('طولي')),
              ButtonSegment<bool>(value: true, label: Text('عرضي')),
            ],
            selected: <bool>{_landscape},
            onSelectionChanged: (v) => setState(() => _landscape = v.first),
          ),
          IconButton(
            tooltip: 'مشاركة PDF',
            icon: const Icon(Icons.share),
            onPressed: _sharePdf,
          ),
        ],
      ),
      body: PdfPreview(
        allowSharing: true,
        allowPrinting: true,
        canChangeOrientation: false,
        canChangePageFormat: false,
        build: (_) => PdfExportService.buildReportPdf(_currentReport),
      ),
    );
  }
}
