import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/shared/l10n/locale_notifier.dart';
import 'package:posfrontend/shared/services/pdf_fonts.dart';

/// One column group of the Product Intelligence table.
class ProductBiSection {
  final String label;
  final List<TableColumn> columns;

  const ProductBiSection({required this.label, required this.columns});
}

/// Builds the Product Intelligence PDF.
///
/// A single table with all 32 columns on an A3 page is technically valid but
/// unreadable: each column gets about 11 mm and the cells drop to 7.5 pt. This
/// writer instead gives every group (Pricing, Inventory, …) its own table, and
/// repeats Product ID and Product Name beside each group. Ten columns at most
/// means the text can stay at 9 pt on A3 landscape, and a page can be read
/// without zooming to a corner.
abstract final class ProductBiExport {
  static const PdfColor _brand = PdfColor.fromInt(0xFF7952DB);
  static const PdfColor _brandTint = PdfColor.fromInt(0xFFF3F0FF);

  static Future<Uint8List> buildPdf({
    required String title,
    required String periodLabel,
    required List<TableColumn> identityColumns,
    required List<ProductBiSection> sections,
    required List<DashboardTableRow> rows,
    String? identityNote,
  }) async {
    final fontBytes = await PdfFonts.forLanguage(
      LocaleNotifier.instance.language,
    );
    final theme = PdfFonts.theme(fontBytes);

    final document = pw.Document(theme: theme, title: title);

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a3.landscape,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 24),
        theme: theme,
        // The default limit of 20 pages is too low for a full history: every
        // row is repeated once per section, so a few hundred transactions
        // already need a dozen pages. Keep a generous ceiling so a valid
        // report is not rejected, while still guarding against a runaway
        // layout.
        maxPages: math.max(40, (rows.length * sections.length / 15).ceil()),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            '$periodLabel  |  ${rows.length} rows  |  '
            'Generated ${_stamp()}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            identityNote ??
                'Each section repeats Product ID and Product Name so a group '
                    'can be read on its own.',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 16),
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) pw.SizedBox(height: 18),
            // The header and table are siblings, not children of a Column:
            // a Column cannot split, so wrapping a long table in one made the
            // whole section overflow and eventually throw. As siblings the
            // table can span pages, and the section keeps a fresh header.
            _sectionHeader(sections[i].label),
            pw.SizedBox(height: 6),
            _sectionTable(
              identityColumns: identityColumns,
              section: sections[i],
              rows: rows,
            ),
          ],
        ],
      ),
    );

    return document.save();
  }

  static pw.Widget _sectionHeader(String label) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: const pw.BoxDecoration(
        color: _brandTint,
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(3)),
      ),
      child: pw.Row(
        children: [
          pw.Container(width: 4, height: 12, color: _brand),
          pw.SizedBox(width: 8),
          pw.Text(
            label.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 0.8,
              color: _brand,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTable({
    required List<TableColumn> identityColumns,
    required ProductBiSection section,
    required List<DashboardTableRow> rows,
  }) {
    final columns = [...identityColumns, ...section.columns];

    return pw.TableHelper.fromTextArray(
      headers: [for (final column in columns) column.label],
      data: [
        for (final row in rows)
          [for (final column in columns) row.display(column)],
      ],
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
      headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 9),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
      cellAlignments: {
        for (var i = 0; i < columns.length; i++)
          if (columns[i].align == TableColumnAlign.right)
            i: pw.Alignment.centerRight,
      },
      headerAlignments: {
        for (var i = 0; i < columns.length; i++)
          if (columns[i].align == TableColumnAlign.right)
            i: pw.Alignment.centerRight,
      },
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      columnWidths: {
        for (var i = 0; i < columns.length; i++)
          i: pw.FlexColumnWidth(columns[i].width),
      },
    );
  }

  static String _stamp() {
    final now = DateTime.now();
    return '${now.year}-${_two(now.month)}-${_two(now.day)} '
        '${_two(now.hour)}:${_two(now.minute)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
