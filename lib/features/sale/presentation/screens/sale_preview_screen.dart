import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/services/receipt_print_service.dart';
import 'package:posfrontend/shared/services/receipt_raster_service.dart';
import 'package:posfrontend/shared/services/sale_output_service.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/custom_back_button.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// Shows the receipt image at the saved roll width. The shop's thermal printer
/// receives the proven text ESC/POS job (image mode wakes it but feeds no
/// paper), so the preview is a visual guide rather than a printed bitmap.
class SalePreviewScreen extends StatefulWidget {
  final String customerName;
  final String? customerPhone;
  final String? customerLocation;
  final String staffName;
  final String voucherNo;
  final String orderId;
  final DateTime dateTime;
  final List<SaleItemEntity> items;
  final double discountPct;
  final double subtotal;
  final double discountAmt;
  final double totalPayable;
  final String paymentMethod;
  final String? notes;
  final String? shopName;
  final String? shopAddress;
  final String? shopPhone;
  final String? shopEmail;
  final String? shopImage;

  const SalePreviewScreen({
    super.key,
    required this.customerName,
    this.customerPhone,
    this.customerLocation,
    required this.staffName,
    required this.voucherNo,
    required this.orderId,
    required this.dateTime,
    required this.items,
    required this.discountPct,
    required this.subtotal,
    required this.discountAmt,
    required this.totalPayable,
    required this.paymentMethod,
    this.notes,
    this.shopName,
    this.shopAddress,
    this.shopPhone,
    this.shopEmail,
    this.shopImage,
  });

  @override
  State<SalePreviewScreen> createState() => _SalePreviewScreenState();
}

class _SalePreviewScreenState extends State<SalePreviewScreen> {
  late final Map<String, dynamic> _args;
  String? _bitmapPaperSize;
  Future<Uint8List>? _bitmapFuture;

  @override
  void initState() {
    super.initState();
    _args = ReceiptPrintService.buildArgs(
      customerName: widget.customerName,
      customerPhone: widget.customerPhone,
      customerLocation: widget.customerLocation,
      staffName: widget.staffName,
      voucherNo: widget.voucherNo,
      orderId: widget.orderId,
      items: widget.items,
      discountPct: widget.discountPct,
      subtotal: widget.subtotal,
      discountAmt: widget.discountAmt,
      totalPayable: widget.totalPayable,
      paymentMethod: widget.paymentMethod,
      notes: widget.notes,
      shopName: widget.shopName,
      shopAddress: widget.shopAddress,
      shopPhone: widget.shopPhone,
      shopEmail: widget.shopEmail,
      shopImage: widget.shopImage,
      dateTime: widget.dateTime,
    );
  }

  Future<Uint8List> _bitmap(String paperSize) {
    if (_bitmapPaperSize != paperSize || _bitmapFuture == null) {
      _bitmapPaperSize = paperSize;
      _bitmapFuture = ReceiptRasterService.render(
        _args,
        paperSize: paperSize,
      );
    }
    return _bitmapFuture!;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: p.surface,
        elevation: 0,
        leading: const CustomBackButton(),
        title: Text(
          context.l10n.t('Invoice Preview'),
          style: TextStyle(
            fontSize: AppTypography.bodyLargeSize,
            fontWeight: FontWeight.w600,
            color: p.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.print, color: AppColors.brandPurple),
            tooltip: 'Print',
            onPressed: () => _print(context),
          ),
        ],
      ),
      body: FutureBuilder<SalePrintSettings>(
        future: SalePrintSettings.load(),
        builder: (context, settingsSnapshot) {
          final settings = settingsSnapshot.data;
          final isWindow = settings?.output == SalePrintSettings.outputWindow;
          final paperSize = isWindow
              ? settings!.windowPaperSize
              : settings?.paperSize ?? '58mm';
          final receiptWidth = isWindow
              ? settings!.effectivePaperWidthMm * (96 / 25.4)
              : 480.0;

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: receiptWidth),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: FutureBuilder<Uint8List>(
                  future: _bitmap(paperSize),
                  builder: (context, bitmapSnapshot) {
                    if (bitmapSnapshot.hasError) {
                      return Text(
                        'Receipt preview failed: ${bitmapSnapshot.error}',
                        style: TextStyle(color: AppColors.red),
                      );
                    }
                    if (!bitmapSnapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }
                    return Image.memory(
                      bitmapSnapshot.data!,
                      width: receiptWidth,
                      fit: BoxFit.fitWidth,
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Only Window Print is wired here: it sends the same text ESC/POS job used
  /// by Wi-Fi print to the configured network printer at the saved Window
  /// roll. Other outputs are left as they were, per the existing till behavior.
  Future<void> _print(BuildContext context) async {
    final settings = await SalePrintSettings.load();
    if (!context.mounted) return;
    if (settings.output != SalePrintSettings.outputWindow) return;
    try {
      await SaleOutputService.printWindow(_args, settings);
    } catch (e) {
      if (!context.mounted) return;
      showErrorDetail(context, e.toString());
    }
  }
}
