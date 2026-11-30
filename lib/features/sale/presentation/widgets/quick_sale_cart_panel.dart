import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/features/product/presentation/entities/catalog_product_view.dart';
import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/features/sale/presentation/viewmodels/sale_view_model.dart';
import 'package:posfrontend/features/sale/presentation/widgets/percent_input_formatter.dart';
import 'package:posfrontend/shared/services/receipt_print_service.dart';
import 'package:posfrontend/shared/services/sale_output_service.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_dimens.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';
import 'package:posfrontend/shared/widgets/cached_product_image.dart';
import 'package:posfrontend/shared/widgets/price_text.dart';
import 'package:posfrontend/features/sale/presentation/widgets/print_settings_sheet.dart';
import 'package:posfrontend/shared/widgets/quantity_control.dart';
import 'package:posfrontend/shared/widgets/shop_scope.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// The cart the quick-sale screen reveals beside the product grid.
///
/// It is deliberately a different shape from the new-sale screen's checkout
/// column: there the cashier is building a considered order, here they are at
/// the till with a queue behind them. So the editable detail (discount,
/// payment method, customer) scrolls with the items, and the two things needed
/// to finish — the running total and `Complete Sale` — are pinned in their own
/// bar at the bottom where they never scroll out of reach.
///
/// The panel owns no state. Everything lives in the [SaleViewModel] it is
/// handed, the same object the new-sale screen uses, so this is a view over a
/// sale rather than a second sale to keep in sync.
class QuickSaleCartPanel extends StatefulWidget {
  const QuickSaleCartPanel({
    super.key,
    required this.sale,
    required this.onClose,
    this.onSaleCompleted,
  });

  final SaleViewModel sale;

  /// Closes the surface this panel is drawn in — the side container on a wide
  /// window, the sheet on a phone.
  final VoidCallback onClose;

  /// Called after a sale is stored, so the screen can refresh stock.
  final VoidCallback? onSaleCompleted;

  @override
  State<QuickSaleCartPanel> createState() => _QuickSaleCartPanelState();
}

class _QuickSaleCartPanelState extends State<QuickSaleCartPanel> {
  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _customerCtrl = TextEditingController();

  /// Mirrored from the shared print sheet so the Current Sale card can show
  /// the active output at a glance. The sheet owns the actual persistence.
  SalePrintSettings _printSettings = const SalePrintSettings(
    output: SalePrintSettings.outputPdf,
    paperSize: '58mm',
  );

  AppPalette get _p => context.palette;
  Color get _titleColor => _p.textPrimary;
  Color get _mutedColor => _p.textSecondary;
  Color get _borderColor => _p.border;

  @override
  void initState() {
    super.initState();
    _loadPrintSettings();
  }

  Future<void> _loadPrintSettings() async {
    final settings = await SalePrintSettings.load();
    if (!mounted) return;
    setState(() => _printSettings = settings);
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _customerCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.sale.isSubmitting || !widget.sale.hasItems) return;
    final name = _customerCtrl.text.trim();
    widget.sale.setCustomerName(name.isEmpty ? 'Customer' : name);
    final staffName = AuthScope.userOf(context)?.fullName ?? 'Staff';

    final success = await widget.sale.submitSale(staffName: staffName);

    if (!success) {
      if (!mounted) return;
      showErrorMessage(
        context,
        widget.sale.errorMessage ?? 'Failed to save sale',
      );
      return;
    }
    if (!mounted) return;

    // Snapshot the sale before the cart is cleared: the receipt describes
    // what was just stored, not whatever gets tapped into next. The voucher
    // and order numbers on the view model are the ones the stored sale used.
    final sale = widget.sale;
    final items = List<SaleItemEntity>.from(sale.items);
    final shop = ShopScope.shopOf(context);
    final args = ReceiptPrintService.buildArgs(
      customerName: name.isEmpty ? 'Customer' : name,
      staffName: staffName,
      voucherNo: 'INV-${sale.voucherRandom}',
      orderId: 'ORD-${sale.orderRandom}',
      items: items,
      discountPct: sale.discountPercent,
      subtotal: sale.subtotal,
      discountAmt: sale.discountAmount,
      totalPayable: sale.totalPayable,
      paymentMethod: sale.paymentMethod,
      shopName: shop?.name,
      shopAddress: shop?.physicalAddress,
      shopPhone: shop?.ownerInformation.phone,
      shopImage: shop?.logoUrl ?? shop?.logoData,
    );

    _customerCtrl.clear();
    _discountCtrl.text = '0';
    widget.sale.clearCart();
    widget.onSaleCompleted?.call();
    showSuccessMessage(context, context.l10n.t('Sale saved successfully!'));

    // One output setting drives both sale surfaces: whatever the new-sale
    // screen's Print Settings sheet chose — share a PDF, Bluetooth thermal,
    // Wi-Fi thermal — is what quick sale does after this sale too. The sale
    // is already stored, so a print failure is only a snackbar; it never
    // undoes the sale.
    final settings = await SalePrintSettings.load();
    if (!mounted) return;
    await _runOutput(args, settings);
  }

  /// Printing is best-effort after a stored sale: report the failure, keep
  /// the till moving — and for the thermal outputs offer the OS print dialog,
  /// so a bad connection still ends with paper rather than an apology.
  Future<void> _runOutput(
    Map<String, dynamic> args,
    SalePrintSettings settings,
  ) async {
    try {
      await SaleOutputService.printAfterSale(args, settings, context: context);
    } catch (e) {
      if (!mounted) return;
      final directThermal =
          settings.isThermal || settings.output == SalePrintSettings.outputWindow;
      final messageKey = settings.output == SalePrintSettings.outputPdf
          ? 'Print failed: {v1}'
          : 'Thermal printing failed: {v1}';
      showErrorDetail(
        context,
        context.l10n
            .t(messageKey)
            .replaceAll('{v1}', context.l10n.t(e.toString())),
        actionLabel: directThermal
            ? context.l10n.t('Open print dialog')
            : null,
        onAction: directThermal
            ? () async {
                try {
                  await ReceiptPrintService.printReceipt(
                    args,
                    settings,
                    context: context,
                  );
                } catch (fallbackError) {
                  if (!mounted) return;
                  showErrorDetail(
                    context,
                    context.l10n
                        .t('Thermal printing failed: {v1}')
                        .replaceAll(
                          '{v1}',
                          context.l10n.t(fallbackError.toString()),
                        ),
                  );
                }
              }
            : null,
      );
    }
  }

  void _confirmClear() {
    if (!widget.sale.hasItems) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: Text(
          context.l10n.t('Clear'),
          style: TextStyle(fontSize: AppTypography.bodyLargeSize, fontWeight: FontWeight.w700),
        ),
        content: Text(
          context.l10n.t('Remove all items from this sale?'),
          style: TextStyle(fontSize: AppTypography.bodySmallSize, color: _mutedColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              context.l10n.t('Cancel'),
              style: TextStyle(color: _mutedColor),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _discountCtrl.text = '0';
              _customerCtrl.clear();
              widget.sale.clearCart();
            },
            child: Text(
              context.l10n.t('Clear'),
              style: TextStyle(color: _p.dangerFg),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The panel is a view over the sale: every quantity change, discount edit
    // and submission state change has to repaint it without a setState.
    return ListenableBuilder(
      listenable: widget.sale,
      builder: (context, _) {
        return Column(
          children: [
            _header(),
            Divider(height: 1, color: _borderColor),
            Expanded(child: _body()),
            Divider(height: 1, color: _borderColor),
            _checkoutBar(),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.brandPurple.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.shopping_basket_outlined,
              color: AppColors.brandPurple,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.t('Current Sale'),
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: _titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n
                      .t('{v1} items')
                      .replaceAll('{v1}', widget.sale.totalItems.toString()),
                  style: AppTypography.labelSmall.copyWith(
                    color: _mutedColor,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: widget.onClose,
            tooltip: context.l10n.t('Close'),
            icon: Icon(Icons.close, size: 20, color: _mutedColor),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    final items = widget.sale.items;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        if (items.isEmpty)
          _emptyHint()
        else ...[
          for (var i = 0; i < items.length; i++)
            _itemRow(index: i, item: items[i]),
          const SizedBox(height: 4),
        ],
        _detailCard(),
        const SizedBox(height: 12),
        _clearButton(),
      ],
    );
  }

  Widget _emptyHint() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.brandPurple.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.touch_app_outlined,
              size: 32,
              color: AppColors.brandPurple,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.t('Tap a product to add it to this sale'),
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(
              color: _mutedColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow({required int index, required SaleItemEntity item}) {
    final variantLine = [
      if (item.size != null && item.size != 'Regular') item.size,
      if (item.color?.isNotEmpty == true) item.color,
    ].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Product image.
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 44,
              height: 44,
              color: _p.chipBg,
              child: item.imageUrl != null
                  ? CachedProductImage(
                      url: item.imageUrl!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      memCacheWidth: 160,
                    )
                  : Icon(
                      CatalogProductView.iconFor(item.category),
                      color: _mutedColor,
                      size: 18,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          // Name + variant + price.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: _titleColor,
                  ),
                ),
                if (variantLine.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    variantLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(
                      color: _mutedColor,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                PriceText(
                  item.unitPrice,
                  style: AppTypography.labelSmall.copyWith(
                    color: _mutedColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Remove button.
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.sale.removeItem(index),
            tooltip: context.l10n.t('Remove'),
            icon: Icon(Icons.delete_outline, size: 17, color: _p.dangerFg),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          // Quantity + line subtotal.
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              QuantityControl(
                quantity: item.quantity,
                onChanged: (next) =>
                    widget.sale.updateItemQuantity(index, next - item.quantity),
              ),
              const SizedBox(height: 6),
              PriceText(
                item.subtotal,
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _titleColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Print output, discount, payment method and customer — everything that can
  /// be edited but is not needed on every single sale, so it scrolls with the
  /// items instead of crowding the pinned checkout bar.
  Widget _detailCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _printSettingsRow(),
          const SizedBox(height: 14),
          _discountRow(),
          const SizedBox(height: 14),
          _paymentDropdown(),
          const SizedBox(height: 14),
          _customerField(),
        ],
      ),
    );
  }

  /// The quick till used to inherit whatever New Sale last printed to, with
  /// no way to see or change it here. This row opens the same shared sheet the
  /// New Sale screen uses and shows the current destination at a glance.
  Widget _printSettingsRow() {
    return GestureDetector(
      onTap: _openPrintSettings,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.brandPurple.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.print_outlined,
                color: AppColors.brandPurple,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.t('Print Settings'),
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_outputLabel(_printSettings.output)}'
                    '${_paperSizeSuffix(_printSettings)}',
                    style: AppTypography.labelSmall.copyWith(
                      color: _mutedColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: _mutedColor),
          ],
        ),
      ),
    );
  }

  String _outputLabel(String output) => switch (output) {
    SalePrintSettings.outputPdf => context.l10n.t('PDF'),
    SalePrintSettings.outputWindow => context.l10n.t('Window Print'),
    SalePrintSettings.outputUsb => context.l10n.t('USB'),
    SalePrintSettings.outputBluetooth => context.l10n.t('Bluetooth'),
    SalePrintSettings.outputWifi => context.l10n.t('Wi-Fi'),
    _ => output,
  };

  /// Show the paper the sale will actually use: Window Print is pinned at
  /// 80mm, direct thermal follows the saved size, and PDF is full-width.
  String _paperSizeSuffix(SalePrintSettings settings) {
    if (settings.output == SalePrintSettings.outputPdf) return '';
    return ' · ${settings.effectivePaperSize}';
  }

  Future<void> _openPrintSettings() async {
    await PrintSettingsSheet.show(
      context,
      onChanged: (settings) {
        if (!mounted) return;
        setState(() => _printSettings = settings);
      },
    );
    // The sheet may have been changed from another surface while it was open;
    // re-read the keys so the row never shows a stale destination.
    await _loadPrintSettings();
  }

  Widget _discountRow() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.t('Subtotal'),
                style: AppTypography.labelSmall.copyWith(
                  color: _mutedColor,
                ),
              ),
              const SizedBox(height: 2),
              PriceText(
                widget.sale.subtotal,
                style: AppTypography.labelMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: _titleColor,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.t('Discount'),
                style: AppTypography.labelSmall.copyWith(
                  color: _mutedColor,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  PriceText(
                    widget.sale.discountAmount,
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 64,
                    child: TextField(
                      controller: _discountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        const PercentInputFormatter(),
                      ],
                      onChanged: (v) => widget.sale.setDiscountPercent(
                        double.tryParse(v) ?? 0,
                      ),
                      textAlign: TextAlign.right,
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        suffixText: '%',
                        suffixStyle: AppTypography.labelSmall.copyWith(
                          color: _mutedColor,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: _p.primary),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paymentDropdown() {
    return Row(
      children: [
        Expanded(
          child: Text(
            context.l10n.t('Payment Method'),
            style: AppTypography.labelMedium.copyWith(
              color: _mutedColor,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            border: Border.all(color: _borderColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: widget.sale.paymentMethod,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, size: 18),
              items: [
                for (final label in const [
                  'Cash',
                  'Card',
                  'Mobile Pay',
                  'Other',
                ])
                  DropdownMenuItem(
                    value: label,
                    child: Text(
                      context.l10n.t(label),
                      style: AppTypography.labelMedium.copyWith(
                        color: _titleColor,
                      ),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) widget.sale.setPaymentMethod(v);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _customerField() {
    return TextField(
      controller: _customerCtrl,
      style: AppTypography.labelMedium.copyWith(
        color: _titleColor,
      ),
      decoration: InputDecoration(
        isDense: true,
        labelText: context.l10n.t('Customer (optional)'),
        labelStyle: AppTypography.labelSmall.copyWith(
          color: _mutedColor,
        ),
        hintText: context.l10n.t('Customer'),
        hintStyle: AppTypography.labelSmall.copyWith(
          color: _p.textMuted,
        ),
        prefixIcon: Icon(Icons.person_outline, size: 18, color: _mutedColor),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: _borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: _borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: _p.primary),
        ),
      ),
    );
  }

  Widget _clearButton() {
    final enabled = widget.sale.hasItems;
    return OutlinedButton.icon(
      onPressed: enabled ? _confirmClear : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: _p.dangerFg,
        side: BorderSide(color: enabled ? _p.borderStrong : _borderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(vertical: 12),
        minimumSize: const Size(double.infinity, 42),
      ),
      icon: const Icon(Icons.delete_sweep_outlined, size: 17),
      label: Text(
        context.l10n.t('Clear'),
        style: AppTypography.labelMedium.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Pinned: the amount and the button that commits it do not scroll away.
  Widget _checkoutBar() {
    final submitting = widget.sale.isSubmitting;
    final canSubmit = widget.sale.hasItems && !submitting;
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: _p.surface,
          border: Border(top: BorderSide(color: _borderColor)),
          boxShadow: [
            BoxShadow(
              color: _p.cardShadow,
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.t('Total'),
                        style: AppTypography.labelSmall.copyWith(
                          color: _mutedColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      PriceText(
                        widget.sale.totalPayable,
                        style: AppTypography.titleSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: _p.accentText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                PressableSaleButton(
                  enabled: canSubmit,
                  submitting: submitting,
                  label: context.l10n.t('Complete Sale'),
                  icon: Icons.check_circle_outline,
                  onTap: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The commit button, shared by the panel and the cart bar so the two cannot
/// drift apart on what "saving" looks like.
class PressableSaleButton extends StatelessWidget {
  final bool enabled;
  final bool submitting;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const PressableSaleButton({
    super.key,
    required this.enabled,
    required this.submitting,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          gradient: enabled
              ? const LinearGradient(
                  colors: [AppColors.brandPurple, AppColors.brandPurpleDark],
                )
              : null,
          color: enabled ? null : context.palette.borderStrong,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (submitting)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              submitting ? context.l10n.t('Saving...') : label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: AppTypography.bodySmallSize,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
