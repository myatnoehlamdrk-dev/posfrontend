import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_tables.dart';
import 'package:posfrontend/shared/l10n/locale_notifier.dart';
import 'package:posfrontend/shared/services/pdf_fonts.dart';

enum ReportFormat { pdf, excel }

/// Builds the downloadable PDF and Excel versions of a dashboard report table.
///
/// Both formats share the same [DashboardTableSpec], so a column added to the
/// on-screen table automatically appears in the exports. The spec supplies the
/// header, the width hint and how each cell is rendered; the rows are the same
/// [DashboardTableRow] objects the table screen draws.
abstract final class DashboardTableExport {
  static Future<Uint8List> build({
    required ReportFormat format,
    required DashboardTableSpec spec,
    required List<String> headers,
    required List<DashboardTableRow> rows,
    required String title,
    required String periodLabel,
  }) async {
    if (format == ReportFormat.pdf) {
      return _buildPdf(
        spec: spec,
        headers: headers,
        rows: rows,
        title: title,
        periodLabel: periodLabel,
      );
    }
    return _buildXlsx(
      spec: spec,
      headers: headers,
      rows: rows,
      title: title,
      periodLabel: periodLabel,
    );
  }

  // ------------------------------------------------------------------- PDF

  static Future<Uint8List> _buildPdf({
    required DashboardTableSpec spec,
    required List<String> headers,
    required List<DashboardTableRow> rows,
    required String title,
    required String periodLabel,
  }) async {
    final fontBytes = await PdfFonts.forLanguage(
      LocaleNotifier.instance.language,
    );
    final theme = PdfFonts.theme(fontBytes);

    final data = [
      for (final row in rows)
        [for (final column in spec.columns) row.display(column)],
    ];

    final rightAligned = <int, pw.AlignmentGeometry>{
      for (var i = 0; i < spec.columns.length; i++)
        if (spec.columns[i].align == TableColumnAlign.right)
          i: pw.Alignment.centerRight,
    };

    final widths = <int, pw.TableColumnWidth>{
      for (var i = 0; i < spec.columns.length; i++)
        i: pw.FlexColumnWidth(spec.columns[i].width),
    };

    final document = pw.Document(theme: theme, title: title);

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a3.landscape,
        margin: const pw.EdgeInsets.all(24),
        theme: theme,
        // The default 20-page ceiling is easy to hit once a transaction
        // report grows past a few hundred rows or a few cells wrap onto
        // several lines. Scale the guard with the data instead of rejecting
        // a valid report.
        maxPages: math.max(20, (rows.length / 10).ceil() + 10),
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
            style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            '$title | $periodLabel | '
            '${rows.length} rows | Generated ${_stamp()}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: data,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headerStyle: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            cellAlignments: rightAligned,
            headerAlignments: rightAligned,
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 3,
              vertical: 2.5,
            ),
            columnWidths: widths,
          ),
        ],
      ),
    );

    return document.save();
  }

  // ----------------------------------------------------------------- Excel

  /// Writes a minimal Office Open XML workbook: one sheet, bold header row,
  /// frozen header, auto-filter, and numeric cells stored as numbers so Excel
  /// can total them.
  static Uint8List _buildXlsx({
    required DashboardTableSpec spec,
    required List<String> headers,
    required List<DashboardTableRow> rows,
    required String title,
    required String periodLabel,
  }) {
    final sheetName = _sheetName(title);
    final sheet = _sheetXml(spec: spec, headers: headers, rows: rows);

    final files = <String, String>{
      '[Content_Types].xml': _contentTypes,
      '_rels/.rels': _rootRels,
      'xl/workbook.xml': _workbookXml(sheetName),
      'xl/_rels/workbook.xml.rels': _workbookRels,
      'xl/styles.xml': _stylesXml,
      'xl/worksheets/sheet1.xml': sheet,
      'docProps/core.xml': _coreXml(title, periodLabel),
      'docProps/app.xml': _appXml,
    };

    final archive = Archive();
    for (final entry in files.entries) {
      final bytes = utf8.encode(entry.value);
      archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
    }

    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static String _sheetXml({
    required DashboardTableSpec spec,
    required List<String> headers,
    required List<DashboardTableRow> rows,
  }) {
    final buffer = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<worksheet xmlns="http://schemas.openxmlformats.org/')
      ..write('spreadsheetml/2006/main">')
      ..write(
        '<sheetViews><sheetView workbookViewId="0">'
        '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" '
        'state="frozen"/></sheetView></sheetViews>',
      )
      ..write('<cols>');

    for (var i = 0; i < spec.columns.length; i++) {
      final width = (spec.columns[i].width / 7.5).clamp(10.0, 45.0);
      buffer.write(
        '<col min="${i + 1}" max="${i + 1}" width="$width" '
        'customWidth="1"/>',
      );
    }
    buffer.write('</cols>');
    buffer.write('<sheetData>');

    // Header row, style 1 = bold on a light fill.
    buffer.write('<row r="1">');
    for (var i = 0; i < headers.length; i++) {
      final ref = '${_columnName(i)}1';
      buffer.write(
        '<c r="$ref" s="1" t="inlineStr"><is>'
        '<t xml:space="preserve">${_xmlEscape(headers[i])}</t></is></c>',
      );
    }
    buffer.write('</row>');

    for (var r = 0; r < rows.length; r++) {
      final rowNumber = r + 2;
      final row = rows[r];
      buffer.write('<row r="$rowNumber">');

      for (var i = 0; i < spec.columns.length; i++) {
        final column = spec.columns[i];
        final ref = '${_columnName(i)}$rowNumber';

        if (column.kind == TableValueKind.number ||
            column.kind == TableValueKind.currency) {
          final value = row.number(column.fieldKey);
          buffer.write('<c r="$ref" s="2"><v>${_number(value)}</v></c>');
          continue;
        }

        final text = row.display(column);
        if (text.isEmpty) continue;
        buffer.write(
          '<c r="$ref" t="inlineStr"><is>'
          '<t xml:space="preserve">${_xmlEscape(text)}</t></is></c>',
        );
      }

      buffer.write('</row>');
    }

    buffer.write('</sheetData>');

    if (spec.columns.isNotEmpty) {
      final lastColumn = _columnName(spec.columns.length - 1);
      buffer.write('<autoFilter ref="A1:$lastColumn${rows.length + 1}"/>');
    }

    buffer.write('</worksheet>');
    return buffer.toString();
  }

  static String get _contentTypes =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
      '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>'
      '</Types>';

  static String get _rootRels =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>'
      '</Relationships>';

  static String _workbookXml(String sheetName) =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="${_xmlEscape(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';

  static String get _workbookRels =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';

  static String get _stylesXml =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="3">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFEDE9FE"/>'
      '<bgColor indexed="64"/></patternFill></fill>'
      '</fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/>'
      '<diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" '
      'borderId="0"/></cellStyleXfs>'
      '<cellXfs count="3">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" '
      'applyFont="1" applyFill="1"/>'
      '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" '
      'applyNumberFormat="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" '
      'builtinId="0"/></cellStyles>'
      '</styleSheet>';

  static String _coreXml(String title, String periodLabel) =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<cp:coreProperties '
      'xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:dcterms="http://purl.org/dc/terms/" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
      '<dc:title>${_xmlEscape(title)}</dc:title>'
      '<dc:subject>${_xmlEscape(periodLabel)}</dc:subject>'
      '<dc:creator>SmartPOS</dc:creator>'
      '<dcterms:created xsi:type="dcterms:W3CDTF">${_isoStamp()}</dcterms:created>'
      '</cp:coreProperties>';

  static String get _appXml =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">'
      '<Application>SmartPOS</Application>'
      '</Properties>';

  // ----------------------------------------------------------------- helpers

  static String _number(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  static String _columnName(int index) {
    var value = index + 1;
    final name = StringBuffer();
    while (value > 0) {
      final remainder = (value - 1) % 26;
      name.writeCharCode(65 + remainder);
      value = (value - 1) ~/ 26;
    }
    return name.toString().split('').reversed.join();
  }

  static String _sheetName(String title) {
    final cleaned = title.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    final name = cleaned.isEmpty ? 'Report' : cleaned;
    return name.length <= 31 ? name : name.substring(0, 31);
  }

  static String _xmlEscape(String value) {
    final out = StringBuffer();
    for (final rune in value.runes) {
      switch (rune) {
        case 0x26:
          out.write('&amp;');
        case 0x3C:
          out.write('&lt;');
        case 0x3E:
          out.write('&gt;');
        case 0x22:
          out.write('&quot;');
        case 0x27:
          out.write('&apos;');
        default:
          // XML 1.0 forbids most control characters.
          if (rune >= 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D) {
            out.writeCharCode(rune);
          }
      }
    }
    return out.toString();
  }

  static String _stamp() {
    final now = DateTime.now();
    return '${now.year}-${_two(now.month)}-${_two(now.day)} '
        '${_two(now.hour)}:${_two(now.minute)}';
  }

  static String _isoStamp() {
    final now = DateTime.now().toUtc();
    return '${now.year}-${_two(now.month)}-${_two(now.day)}'
        'T${_two(now.hour)}:${_two(now.minute)}:${_two(now.second)}Z';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
