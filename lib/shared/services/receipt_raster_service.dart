import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show BuildContext;

import 'package:posfrontend/core/extensions/datetime_extensions.dart';
import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/core/network/media_url.dart';
import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';

/// Renders the receipt directly to pixels at ESC/POS dot width.
///
/// This deliberately does **not** capture a Flutter widget tree. Offscreen
/// capture needs a live overlay/frame loop and can be blocked by cross-origin
/// images; a printer must not depend on either. The layout below is the single
/// source used by the preview, the thermal job and the printer-driver PDF, so
/// all three are the same bitmap byte-for-byte.
abstract final class ReceiptRasterService {
  static const int width80MmPx = 576;
  static const int width58MmPx = 384;

  static const int _white = 0xFFFFFFFF;
  static const int _ink = 0xFF111827;
  static const int _muted = 0xFF6B7280;
  static const int _line = 0xFFD1D5DB;
  static const int _tint = 0xFFF3E8FF;
  static const int _success = 0xFF16A34A;
  static const int _warningBg = 0xFFFFF7ED;
  static const int _warningFg = 0xFF9A3412;

  static double pageWidthMm(String paperSize) =>
      paperSize == '80mm' ? 80.0 : 58.0;

  static int targetWidthPx(String paperSize) =>
      paperSize == '80mm' ? width80MmPx : width58MmPx;

  static double logicalWidthPx(String paperSize) =>
      pageWidthMm(paperSize) * (96 / 25.4);

  /// Backwards-compatible entry point used by the print services.
  ///
  /// [context] is accepted so call sites stay unchanged, but rendering no
  /// longer depends on any widget, overlay, frame callback or mounted state.
  static Future<Uint8List> capture(
    BuildContext? context,
    Map<String, dynamic> args, {
    required String paperSize,
  }) =>
      render(args, paperSize: paperSize);

  /// Builds the receipt PNG. Safe to call before the UI is mounted and from a
  /// background failure handler.
  static Future<Uint8List> render(
    Map<String, dynamic> args, {
    required String paperSize,
  }) async {
    final width = targetWidthPx(paperSize);
    final margin = paperSize == '80mm' ? 28.0 : 18.0;
    final layout = _ReceiptLayout(width: width.toDouble(), margin: margin);

    final logoBytes = await _shopImageBytes(args['shopImage'] as String?);
    await _addHeader(layout, args, logoBytes, margin);

    layout.addDivider();
    layout.addKeyValue('Voucher ID', args['voucherNo']);
    layout.addKeyValue('Order ID', args['orderId']);
    final dateTime = args['dateTime'] as DateTime? ?? DateTime.now();
    layout.addKeyValue('Date', dateTime.toShortDate());
    layout.addKeyValue('Time', dateTime.toFormattedDateTime().split(' ').skip(1).join(' '));
    layout.addKeyValue('Staff', args['staffName']);
    layout.addDivider();

    layout.addText(
      'Customer',
      fontSize: 13,
      bold: true,
      color: _ink,
      gapAfter: 6,
    );
    layout.addKeyValue('Name', args['customerName'], boldValue: true);
    layout.addKeyValue('Phone', args['customerPhone']);
    layout.addKeyValue('Location', args['customerLocation']);
    layout.addDivider();

    layout.addRow(
      [
        _Cell('Item', flex: 4, bold: true, color: _muted),
        _Cell('Qty', flex: 1, align: ui.TextAlign.center, bold: true, color: _muted),
        _Cell('Price', flex: 2, align: ui.TextAlign.right, bold: true, color: _muted),
        _Cell('Total', flex: 2, align: ui.TextAlign.right, bold: true, color: _muted),
      ],
      gapAfter: 4,
    );

    final items =
        (args['items'] as List?)?.whereType<SaleItemEntity>().toList() ??
            const <SaleItemEntity>[];
    for (final item in items) {
      final variant = [
        if (item.size != null && item.size != 'Regular') item.size,
        if (item.color?.isNotEmpty == true) item.color,
      ].where((e) => e != null && e.isNotEmpty).join(', ');
      layout.addRow(
        [
          _Cell(
            variant.isEmpty ? item.productName : '${item.productName} ($variant)',
            flex: 4,
            bold: true,
            color: _ink,
            maxLines: 2,
          ),
          _Cell('${item.quantity}', flex: 1, align: ui.TextAlign.center),
          _Cell(item.unitPrice.withCommas(),
              flex: 2, align: ui.TextAlign.right, fontSize: 11),
          _Cell(item.subtotal.withCommas(),
              flex: 2, align: ui.TextAlign.right, bold: true, fontSize: 11),
        ],
        gapAfter: 4,
      );
    }
    layout.addDivider(thickness: 2);

    final subtotal = (args['subtotal'] as num?)?.toDouble() ?? 0;
    final discountPct = (args['discountPct'] as num?)?.toDouble() ?? 0;
    final discountAmt = (args['discountAmt'] as num?)?.toDouble() ?? 0;
    final totalPayable = (args['totalPayable'] as num?)?.toDouble() ?? 0;

    layout.addKeyValue('Subtotal', subtotal.withCommas());
    if (discountPct > 0) {
      layout.addKeyValue(
        'Discount (${discountPct.asPercent()}%)',
        '-${discountAmt.withCommas()}',
        boldValue: true,
      );
    }
    layout.addRow(
      [
        _Cell('TOTAL', flex: 5, bold: true, fontSize: 15, color: _ink),
        _Cell(totalPayable.withCommas(),
            flex: 3, align: ui.TextAlign.right, bold: true, fontSize: 15, color: _ink),
      ],
      gapAfter: 8,
    );
    layout.addPaymentChip(args['paymentMethod']?.toString() ?? '');

    final notes = args['notes'] as String?;
    if (notes != null && notes.isNotEmpty) {
      layout.addNotes(notes);
    }

    layout.addText(
      'Thank you for your purchase!',
      fontSize: 13,
      bold: true,
      color: _success,
      align: ui.TextAlign.center,
      gapAfter: 4,
    );
    layout.addText(
      'Total Items: ${items.length}',
      fontSize: 11,
      color: _muted,
      align: ui.TextAlign.center,
    );

    return layout.encode();
  }

  static Future<void> _addHeader(
    _ReceiptLayout layout,
    Map<String, dynamic> args,
    Uint8List? logoBytes,
    double margin,
  ) async {
    final header = _ReceiptLayout(width: layout.width, margin: margin);
    await header.addLogo(logoBytes);
    header.addText('${args['shopName'] ?? ''}',
        fontSize: 16, bold: true, color: _white, gapAfter: 4);
    header.addText('${args['shopAddress'] ?? ''}',
        fontSize: 11, color: 0xFFE5E7EB, gapAfter: 2);
    header.addText('${args['shopPhone'] ?? ''}',
        fontSize: 11, color: 0xFFE5E7EB, gapAfter: 2);
    header.addText('${args['shopEmail'] ?? ''}',
        fontSize: 11, color: 0xFFE5E7EB, gapAfter: 8);
    header.addText('INVOICE',
        fontSize: 18, bold: true, color: _white, gapAfter: 4);
    header.addText('${args['voucherNo'] ?? ''}',
        fontSize: 12, color: 0xFFE5E7EB, gapAfter: 0);

    final headerHeight = header.y + 14;
    layout.addRect(
      x: 0,
      y: 0,
      width: layout.width,
      height: headerHeight,
      color: AppColors.brandPurpleDark.toARGB32(),
    );
    layout.append(header, offsetY: 0);
    layout.y = headerHeight;
  }

  /// Reads a shop logo without ever touching a browser canvas, so cross-origin
  /// URLs cannot make the receipt render fail. Network errors degrade to the
  /// placeholder instead of blocking the sale's print.
  static Future<Uint8List?> _shopImageBytes(String? value) async {
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('data:image')) {
      final comma = value.indexOf(',');
      if (comma > 0) {
        try {
          return base64Decode(value.substring(comma + 1));
        } catch (_) {
          return null;
        }
      }
    }
    final url = resolveMediaUrl(value);
    if (url == null || !url.startsWith('http')) {
      try {
        return base64Decode(value);
      } catch (_) {
        return null;
      }
    }
    try {
      final response = await Dio().get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
        ),
      );
      return response.data == null ? null : Uint8List.fromList(response.data!);
    } catch (_) {
      return null;
    }
  }
}

class _Cell {
  const _Cell(
    this.text, {
    required this.flex,
    this.align = ui.TextAlign.left,
    this.bold = false,
    this.color = ReceiptRasterService._ink,
    this.fontSize = 12,
    this.maxLines = 1,
  });

  final String text;
  final int flex;
  final ui.TextAlign align;
  final bool bold;
  final int color;
  final double fontSize;
  final int maxLines;
}

class _PaintOp {
  const _PaintOp(this.y, this.paint);

  final double y;
  final void Function(ui.Canvas canvas) paint;
}

class _ReceiptLayout {
  _ReceiptLayout({required this.width, required this.margin});

  final double width;
  final double margin;
  final List<_PaintOp> _ops = <_PaintOp>[];
  double y = 0;

  double get contentWidth => width - margin * 2;

  void append(_ReceiptLayout other, {required double offsetY}) {
    for (final op in other._ops) {
      _ops.add(_PaintOp(op.y + offsetY, op.paint));
    }
  }

  void addRect({
    required double x,
    required double y,
    required double width,
    required double height,
    required int color,
  }) {
    final top = this.y + y;
    _ops.add(
      _PaintOp(top, (canvas) {
        canvas.drawRect(
          ui.Rect.fromLTWH(x, top, width, height),
          ui.Paint()..color = ui.Color(color),
        );
      }),
    );
  }

  void addText(
    String text, {
    double fontSize = 12,
    bool bold = false,
    int color = ReceiptRasterService._ink,
    ui.TextAlign align = ui.TextAlign.left,
    double gapAfter = 4,
    int maxLines = 1,
    double? x,
    double? maxWidth,
  }) {
    if (text.isEmpty) {
      y += fontSize * 0.6 + gapAfter;
      return;
    }
    final paragraph = _paragraph(
      text,
      width: maxWidth ?? contentWidth,
      fontSize: fontSize,
      bold: bold,
      color: color,
      align: align,
      maxLines: maxLines,
    );
    final left = x ?? margin;
    final top = y;
    _ops.add(
      _PaintOp(top, (canvas) {
        canvas.drawParagraph(paragraph, ui.Offset(left, top));
      }),
    );
    y += paragraph.height + gapAfter;
  }

  void addRow(
    List<_Cell> cells, {
    double gap = 6,
    double gapAfter = 4,
  }) {
    final totalFlex = cells.fold<int>(0, (sum, cell) => sum + cell.flex);
    final cellGap = cells.length > 1 ? gap : 0.0;
    final available = contentWidth - cellGap * (cells.length - 1);
    var left = margin;
    var height = 0.0;
    for (final cell in cells) {
      final cellWidth = available * cell.flex / totalFlex;
      final paragraph = _paragraph(
        cell.text,
        width: cellWidth,
        fontSize: cell.fontSize,
        bold: cell.bold,
        color: cell.color,
        align: cell.align,
        maxLines: cell.maxLines,
      );
      final x = left;
      final top = y;
      _ops.add(
        _PaintOp(top, (canvas) {
          canvas.drawParagraph(paragraph, ui.Offset(x, top));
        }),
      );
      left += cellWidth + cellGap;
      if (paragraph.height > height) height = paragraph.height;
    }
    y += height + gapAfter;
  }

  void addKeyValue(String label, Object? value, {bool boldValue = false}) {
    if (value == null || value.toString().isEmpty) return;
    addRow(
      [
        _Cell(label, flex: 2, color: ReceiptRasterService._muted, fontSize: 11),
        _Cell(value.toString(),
            flex: 3,
            align: ui.TextAlign.right,
            bold: boldValue,
            fontSize: 11),
      ],
      gap: 12,
      gapAfter: 5,
    );
  }

  void addDivider({double thickness = 1, double gapAfter = 8}) {
    final top = y;
    _ops.add(
      _PaintOp(top, (canvas) {
        canvas.drawRect(
          ui.Rect.fromLTWH(margin, top, contentWidth, thickness),
          ui.Paint()..color = const ui.Color(ReceiptRasterService._line),
        );
      }),
    );
    y += thickness + gapAfter;
  }

  void addPaymentChip(String method) {
    const height = 34.0;
    final top = y;
    final rect = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(margin, top, contentWidth, height),
      const ui.Radius.circular(8),
    );
    _ops.add(
      _PaintOp(top, (canvas) {
        canvas.drawRRect(rect, ui.Paint()..color = const ui.Color(ReceiptRasterService._tint));
      }),
    );
    final label = _paragraph('Payment Method',
        width: contentWidth * 0.4,
        fontSize: 11,
        color: ReceiptRasterService._muted);
    final value = _paragraph(method,
        width: contentWidth * 0.55,
        fontSize: 11,
        bold: true,
        color: AppColors.brandPurple.toARGB32(),
        align: ui.TextAlign.right);
    final textTop = top + (height - label.height) / 2;
    _ops.add(
      _PaintOp(textTop, (canvas) {
        canvas.drawParagraph(label, ui.Offset(margin + 10, textTop));
        canvas.drawParagraph(
            value, ui.Offset(margin + contentWidth * 0.4, textTop));
      }),
    );
    y += height + 10;
  }

  void addNotes(String notes) {
    const padding = 10.0;
    final text = _paragraph(
      'Notes: $notes',
      width: contentWidth - padding * 2,
      fontSize: 11,
      color: ReceiptRasterService._warningFg,
      maxLines: 3,
    );
    final height = text.height + padding * 2;
    final top = y;
    final rect = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(margin, top, contentWidth, height),
      const ui.Radius.circular(8),
    );
    _ops.add(
      _PaintOp(top, (canvas) {
        canvas.drawRRect(
            rect, ui.Paint()..color = const ui.Color(ReceiptRasterService._warningBg));
        canvas.drawParagraph(
            text, ui.Offset(margin + padding, top + padding));
      }),
    );
    y += height + 10;
  }

  Future<void> addLogo(Uint8List? logoBytes) async {
    const size = 52.0;
    final top = y;
    if (logoBytes == null || logoBytes.isEmpty) {
      final rect = ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(margin, top, size, size),
        const ui.Radius.circular(10),
      );
      _ops.add(
        _PaintOp(top, (canvas) {
          canvas.drawRRect(
            rect,
            ui.Paint()..color = const ui.Color(0x33FFFFFF),
          );
        }),
      );
    } else {
      try {
        final codec = await ui.instantiateImageCodec(logoBytes,
            targetWidth: size.toInt(), targetHeight: size.toInt());
        final frame = await codec.getNextFrame();
        final image = frame.image;
        codec.dispose();
        _ops.add(
          _PaintOp(top, (canvas) {
            canvas.drawImageRect(
              image,
              ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
              ui.Rect.fromLTWH(margin, top, size, size),
              ui.Paint(),
            );
          }),
        );
      } catch (_) {
        // The placeholder above is not added when decoding fails, but the
        // header text still prints, which is the important part.
      }
    }
    y += size + 10;
  }

  Future<Uint8List> encode() async {
    final height = (y + 16).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, width, height.toDouble()));
    for (final op in _ops) {
      op.paint(canvas);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Receipt bitmap could not be encoded as PNG.');
    }
    return byteData.buffer.asUint8List();
  }

  static ui.Paragraph _paragraph(
    String text, {
    required double width,
    required double fontSize,
    bool bold = false,
    int color = ReceiptRasterService._ink,
    ui.TextAlign align = ui.TextAlign.left,
    int maxLines = 1,
  }) {
    final builder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        fontSize: fontSize,
        fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.normal,
        textAlign: align,
        maxLines: maxLines,
        ellipsis: '…',
      ),
    );
    builder.pushStyle(
      ui.TextStyle(
        color: ui.Color(color),
        fontSize: fontSize,
        fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.normal,
      ),
    );
    builder.addText(text);
    final paragraph = builder.build();
    paragraph.layout(ui.ParagraphConstraints(width: width <= 0 ? 1 : width));
    return paragraph;
  }
}
