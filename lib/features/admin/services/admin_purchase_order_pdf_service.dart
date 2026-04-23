import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:western_malabar/features/admin/models/admin_purchase_order_model.dart';

class AdminPurchaseOrderPdfService {
  const AdminPurchaseOrderPdfService();

  Future<void> exportBrandSectionPdf({
    required AdminPurchaseOrderBrandSection section,
    required AdminPurchaseOrderQuery query,
    required Map<String, int> editedQuantities,
  }) async {
    final bytes = await buildBrandSectionPdf(
      section: section,
      query: query,
      editedQuantities: editedQuantities,
    );

    final safeBrand = section.brandName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    await Printing.sharePdf(
      bytes: bytes,
      filename:
          'purchase_order_${safeBrand.isEmpty ? 'brand' : safeBrand}_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
    );
  }

  Future<Uint8List> buildBrandSectionPdf({
    required AdminPurchaseOrderBrandSection section,
    required AdminPurchaseOrderQuery query,
    required Map<String, int> editedQuantities,
  }) async {
    final pdf = pw.Document();
    final generatedAt = DateTime.now();

    final effectiveLines = section.lines
        .map((line) => (
              line: line,
              qty: (editedQuantities[line.productId] ?? line.suggestedOrderQty)
                  .clamp(0, 999999),
            ))
        .where((entry) => entry.qty > 0)
        .toList();

    final totalQty = effectiveLines.fold<int>(0, (sum, entry) => sum + entry.qty);
    final totalCost = effectiveLines.fold<int>(
      0,
      (sum, entry) => sum + entry.line.estimatedCostForQty(entry.qty),
    );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: const pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
        ),
        build: (context) => [
          _buildHeader(
            section: section,
            query: query,
            generatedAt: generatedAt,
            totalQty: totalQty,
            totalCost: totalCost,
          ),
          pw.SizedBox(height: 18),
          _buildSupplierNotes(),
          pw.SizedBox(height: 18),
          _buildDemandSummary(
            section: section,
            query: query,
          ),
          pw.SizedBox(height: 18),
          _buildTable(
            effectiveLines: effectiveLines,
          ),
          pw.SizedBox(height: 16),
          _buildFooterNote(),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader({
    required AdminPurchaseOrderBrandSection section,
    required AdminPurchaseOrderQuery query,
    required DateTime generatedAt,
    required int totalQty,
    required int totalCost,
  }) {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

    return pw.Container(
      padding: const pw.EdgeInsets.all(18),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F5F1FB'),
        borderRadius: pw.BorderRadius.circular(16),
        border: pw.Border.all(color: PdfColor.fromHex('#D7C8EE')),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Purchase Order Draft',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#2A2F3A'),
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    section.brandName,
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#5B6475'),
                    ),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#2A2F3A'),
                  borderRadius: pw.BorderRadius.circular(999),
                ),
                child: pw.Text(
                  query.demandWindow.label,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _metaPill('Generated', dateFormat.format(generatedAt)),
              _metaPill('Cover Days', '${query.coverDays}'),
              _metaPill('Safety Stock', '${query.safetyStock}'),
              _metaPill('Lines', '${section.lines.length}'),
              _metaPill('Final Qty', '$totalQty'),
              _metaPill('Est. Cost', _money(totalCost)),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSupplierNotes() {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromHex('#E5E7EB')),
        borderRadius: pw.BorderRadius.circular(14),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Supplier Details',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text('Supplier: ______________________________'),
          pw.SizedBox(height: 8),
          pw.Text('Contact: _______________________________'),
          pw.SizedBox(height: 8),
          pw.Text('Phone / Email: _________________________'),
        ],
      ),
    );
  }

  pw.Widget _buildDemandSummary({
    required AdminPurchaseOrderBrandSection section,
    required AdminPurchaseOrderQuery query,
  }) {
    final delivered = section.lines.fold<int>(
      0,
      (sum, line) => sum + line.deliveredDemand,
    );
    final pipeline = section.lines.fold<int>(
      0,
      (sum, line) => sum + line.pipelineDemand,
    );
    final stock = section.lines.fold<int>(
      0,
      (sum, line) => sum + line.stockQty,
    );

    return pw.Row(
      children: [
        _summaryCard(
          'Delivered Demand',
          '$delivered',
          PdfColor.fromHex('#1B8E3E'),
          PdfColor.fromHex('#ECFDF3'),
        ),
        pw.SizedBox(width: 10),
        _summaryCard(
          'Pipeline Demand',
          '$pipeline',
          PdfColor.fromHex('#1565C0'),
          PdfColor.fromHex('#EAF5FF'),
        ),
        pw.SizedBox(width: 10),
        _summaryCard(
          'Current Stock',
          '$stock',
          PdfColor.fromHex('#8A6700'),
          PdfColor.fromHex('#FFF8E7'),
        ),
        pw.SizedBox(width: 10),
        _summaryCard(
          'Rule',
          '${query.coverDays}d cover + ${query.safetyStock} safety',
          PdfColor.fromHex('#2A2F3A'),
          PdfColor.fromHex('#F3F4F6'),
        ),
      ],
    );
  }

  pw.Widget _buildTable({
    required List<({AdminPurchaseOrderLine line, int qty})> effectiveLines,
  }) {
    return pw.TableHelper.fromTextArray(
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.centerLeft,
      headerStyle: pw.TextStyle(
        fontSize: 9.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      cellStyle: const pw.TextStyle(
        fontSize: 9,
      ),
      headerDecoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#2A2F3A'),
      ),
      rowDecoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      headers: const [
        '#',
        'Product',
        'Barcode',
        'Stock',
        'Delivered',
        'Pipeline',
        'Final Qty',
        'Unit Cost',
        'Line Total',
      ],
      data: List<List<String>>.generate(
        effectiveLines.length,
        (index) {
          final entry = effectiveLines[index];
          final line = entry.line;
          return [
            '${index + 1}',
            line.productName,
            line.barcode?.trim().isNotEmpty == true ? line.barcode! : '-',
            '${line.stockQty}',
            '${line.deliveredDemand}',
            '${line.pipelineDemand}',
            '${entry.qty}',
            _money(line.unitCostCents ?? 0),
            _money(line.estimatedCostForQty(entry.qty)),
          ];
        },
      ),
      columnWidths: const {
        0: pw.FixedColumnWidth(18),
        1: pw.FlexColumnWidth(2.8),
        2: pw.FlexColumnWidth(1.6),
        3: pw.FixedColumnWidth(30),
        4: pw.FixedColumnWidth(40),
        5: pw.FixedColumnWidth(38),
        6: pw.FixedColumnWidth(42),
        7: pw.FixedColumnWidth(48),
        8: pw.FixedColumnWidth(52),
      },
    );
  }

  pw.Widget _buildFooterNote() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F9FAFB'),
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Text(
        'This document is a demand-based purchase planning draft. Final supplier details and GRN posting remain manual in MVP.',
        style: const pw.TextStyle(
          fontSize: 9,
          color: PdfColors.grey700,
        ),
      ),
    );
  }

  pw.Widget _summaryCard(
    String label,
    String value,
    PdfColor foreground,
    PdfColor background,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: background,
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _metaPill(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(999),
      ),
      child: pw.Text(
        '$label: $value',
        style: const pw.TextStyle(
          fontSize: 9,
        ),
      ),
    );
  }

  String _money(int cents) => 'GBP ${(cents / 100).toStringAsFixed(2)}';
}
