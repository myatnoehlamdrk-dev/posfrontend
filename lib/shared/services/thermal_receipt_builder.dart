import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import 'package:posfrontend/core/extensions/datetime_extensions.dart';
import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/shared/l10n/app_language.dart';
import 'package:posfrontend/shared/l10n/app_strings.dart';

/// Renders the sale receipt as ESC/POS bytes for a thermal printer.
///
/// The shop's printer prints characters but ignores ESC/POS positioning and
/// style commands (`ESC $`, `ESC a`, `ESC E`, `GS !`). Columns and centering are
/// therefore built with **spaces**, which every printer renders, and the only
/// control codes left are reset, feed and cut. This is why the paper still has
/// a layout even when the printer understands no styling commands at all.
class ThermalReceiptBuilder {
  static const int _width58 = 32;
  static const int _width80 = 48;

  /// Builds the job for the roll [paperSize] (`'58mm'` or `'80mm'`).
  static Future<List<int>> build(
    Map<String, dynamic> args, {
    required String paperSize,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(
      paperSize == '80mm' ? PaperSize.mm80 : PaperSize.mm58,
      profile,
    );

    // Print is English by design, exactly like the PDF receipt: one receipt
    // style for every shop, whatever language the UI runs in.
    final t = AppStrings.ofLanguage(AppLanguage.english);
    final dateTime = args['dateTime'] as DateTime;
    final items = (args['items'] as List).whereType<SaleItemEntity>().toList();
    final width = paperSize == '80mm' ? _width80 : _width58;

    final qtyWidth = width == _width58 ? 4 : 5;
    final totalWidth = width == _width58 ? 9 : 11;
    final itemWidth = width - qtyWidth - totalWidth - 2;

    var bytes = <int>[];

    void addLine(String text) {
      bytes.addAll(utf8.encode('${_fit(text, width)}\n'));
    }

    void addPair(String label, Object? value) {
      final row = _pair(label, value, width);
      if (row != null) addLine(row);
    }

    bytes += generator.reset();

    // --- Shop block -------------------------------------------------------
    final shopName = args['shopName'] as String?;
    if (shopName != null && shopName.isNotEmpty) {
      addLine(_center(shopName, width));
    }
    addPair(t.t('Location'), args['shopAddress']);
    addPair(t.t('Shop Contact'), args['shopPhone']);
    addPair(t.t('Invoice no'), args['voucherNo']);
    addLine(_rule(width));

    // --- Who / when -------------------------------------------------------
    addPair(t.t('Date'), dateTime.toShortDate());
    addPair(
      t.t('Time'),
      dateTime.toFormattedDateTime().split(' ').skip(1).join(' '),
    );
    addPair(t.t('Customer'), args['customerName']);
    addPair(t.t('Phone'), args['customerPhone']);
    addPair(t.t('Location'), args['customerLocation']);
    addLine(_rule(width));

    // --- Items ------------------------------------------------------------
    addLine(
      _columns(
        t.t('Item'),
        t.t('Qty'),
        t.t('Total'),
        itemWidth,
        qtyWidth,
        totalWidth,
      ),
    );
    addLine(_rule(width));
    for (final item in items) {
      final lines = _wrap(item.productName, itemWidth);
      for (var i = 0; i < lines.length; i++) {
        addLine(
          _columns(
            lines[i],
            i == 0 ? '${item.quantity}' : '',
            i == 0 ? item.subtotal.withCommas() : '',
            itemWidth,
            qtyWidth,
            totalWidth,
          ),
        );
      }
    }
    addLine(_rule(width));

    // --- Summary ----------------------------------------------------------
    final subtotal = (args['subtotal'] as num?)?.toDouble() ?? 0;
    final discountPct = (args['discountPct'] as num?)?.toDouble() ?? 0;
    final discountAmt = (args['discountAmt'] as num?)?.toDouble() ?? 0;
    final totalPayable = (args['totalPayable'] as num?)?.toDouble() ?? 0;

    addPair(t.t('Subtotal'), subtotal.withCommas());
    if (discountPct > 0) {
      addPair(
        t.t('Discount ({v1}%)').replaceAll('{v1}', discountPct.asPercent()),
        '-${discountAmt.withCommas()}',
      );
    }
    addLine(_rule(width, ch: '='));
    addPair(t.t('TOTAL'), totalPayable.withCommas());
    addPair(t.t('Payment'), args['paymentMethod']);

    final notes = args['notes'] as String?;
    if (notes != null && notes.isNotEmpty) {
      final note = t.t('Notes: {v1}').replaceAll('{v1}', notes);
      for (final line in _wrap(note, width)) {
        addLine(line);
      }
    }

    // --- Footer -----------------------------------------------------------
    addLine(_center(t.t('Thank you!'), width));
    addLine(
      _center(
        t.t('Items: {v1}').replaceAll('{v1}', '${items.length}'),
        width,
      ),
    );
    bytes += generator.feed(1);
    // Printers without a cutter ignore the cut command; they just keep
    // feeding, which is why the trailing feed comes before it.
    bytes += generator.cut();

    return bytes;
  }

  /// Label left, value right. Built from spaces so the printer cannot ignore
  /// it the way it ignores `ESC $` absolute positioning.
  static String? _pair(String label, Object? value, int width) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return null;
    if (label.length >= width) return _fit('$label $text', width);
    final valueWidth = width - label.length - 1;
    return '${label.padRight(width - _fit(text, valueWidth).length)}'
        '${_fit(text, valueWidth)}';
  }

  /// Three columns joined by single spaces. Every printer renders spaces.
  static String _columns(
    String left,
    String center,
    String right,
    int leftWidth,
    int centerWidth,
    int rightWidth,
  ) =>
      '${_fit(left, leftWidth).padRight(leftWidth)} '
      '${_center(_fit(center, centerWidth), centerWidth)} '
      '${_fit(right, rightWidth).padLeft(rightWidth)}';

  static String _center(String text, int width) {
    if (text.length >= width) return _fit(text, width);
    final spare = width - text.length;
    final left = spare ~/ 2;
    return "${' ' * left}$text${' ' * (spare - left)}";
  }

  static String _rule(int width, {String ch = '-'}) => ch * width;

  static String _fit(String text, int width) =>
      text.length <= width ? text : text.substring(0, width);

  static List<String> _wrap(String text, int width) {
    if (text.isEmpty) return const [''];
    final lines = <String>[];
    var rest = text;
    while (rest.length > width) {
      lines.add(rest.substring(0, width));
      rest = rest.substring(width);
    }
    lines.add(rest);
    return lines;
  }
}
