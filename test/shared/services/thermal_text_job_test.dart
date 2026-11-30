import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/shared/services/receipt_print_service.dart';
import 'package:posfrontend/shared/services/thermal_receipt_builder.dart';

/// The shop printer wakes on ESC/POS raster images but feeds no paper, so the
/// jobs sent to every thermal output must stay on the proven text commands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> printArgs() => ReceiptPrintService.buildArgs(
        customerName: 'Test Customer',
        staffName: 'Staff',
        voucherNo: 'INV-1',
        orderId: 'ORD-1',
        items: const <SaleItemEntity>[],
        discountPct: 0,
        subtotal: 1000,
        discountAmt: 0,
        totalPayable: 1000,
        paymentMethod: 'Cash',
        dateTime: DateTime(2026, 11, 30, 12, 30),
      );

  bool containsSequence(List<int> bytes, List<int> sequence) {
    if (sequence.isEmpty || bytes.length < sequence.length) return false;
    for (var i = 0; i <= bytes.length - sequence.length; i++) {
      var matches = true;
      for (var j = 0; j < sequence.length; j++) {
        if (bytes[i + j] != sequence[j]) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }

  test('thermal job is ESC/POS text with feed and cut, never a raster image',
      () async {
    for (final paperSize in <String>['58mm', '80mm']) {
      final job = await ThermalReceiptBuilder.build(
        printArgs(),
        paperSize: paperSize,
      );

      expect(job, isNotEmpty);
      expect(job.first, 0x1B, reason: 'job must start with ESC reset');
      final printed = String.fromCharCodes(job);
      expect(printed, contains('Invoice no'));
      expect(printed, contains(RegExp(r'Item\s+Qty\s+Total')));
      expect(
        printed,
        contains(RegExp(r'^\s+Thank you!', multiLine: true)),
        reason: 'footer must be centred with spaces, not ESC a',
      );
      expect(job.contains(0x1D), isTrue, reason: 'job must contain cut/feed');
      expect(containsSequence(job, const [0x1B, 0x2A]), isFalse,
          reason: 'ESC * raster image must not be used');
      expect(containsSequence(job, const [0x1D, 0x76, 0x30]), isFalse,
          reason: 'GS v 0 raster image must not be used');

      // The shop printer ignores these commands. Layout is done with spaces,
      // so keep them out of the job permanently.
      expect(containsSequence(job, const [0x1B, 0x24]), isFalse,
          reason: r'ESC $ absolute positioning must not be used');
      expect(containsSequence(job, const [0x1B, 0x61]), isFalse,
          reason: 'ESC a alignment must not be used');
      expect(containsSequence(job, const [0x1B, 0x45]), isFalse,
          reason: 'ESC E bold must not be used');
      expect(containsSequence(job, const [0x1D, 0x21]), isFalse,
          reason: 'GS ! character size must not be used');
    }
  });

  test('window print keeps its own saved roll size', () {
    final settings = SalePrintSettings(
      output: SalePrintSettings.outputWindow,
      paperSize: '58mm',
      windowPaperSize: '80mm',
    );

    expect(settings.effectivePaperSize, '80mm');
    expect(settings.effectivePaperWidthMm, 80.0);
  });
}
