import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:flutter/services.dart';
import 'package:posfrontend/core/extensions/datetime_extensions.dart';
import 'package:posfrontend/features/cart/data/cart_store.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';
import 'package:posfrontend/shared/widgets/shop_scope.dart';
import 'package:posfrontend/features/sale/domain/entities/sale.dart';
import 'package:posfrontend/features/customer/data/repositories/customer_repository_impl.dart';
import 'package:posfrontend/features/sale/data/repositories/sale_repository_impl.dart';
import 'package:posfrontend/features/sale/data/repositories/sale_product_repository_impl.dart';
import 'package:posfrontend/features/sale/presentation/screens/sale_preview_screen.dart';
import 'package:posfrontend/features/sale/presentation/viewmodels/sale_view_model.dart';
import 'package:posfrontend/features/sale/presentation/widgets/percent_input_formatter.dart';
import 'package:posfrontend/shared/services/receipt_print_service.dart';
import 'package:posfrontend/shared/services/sale_output_service.dart';
import 'package:posfrontend/features/sale/presentation/screens/sale_items_screen.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/price_text.dart';
import 'package:posfrontend/shared/widgets/totals_panel.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/app_top_bar.dart'
    show navigateToDashboard;
import 'package:posfrontend/shared/widgets/cached_product_image.dart';
import 'package:posfrontend/features/sale/presentation/widgets/print_settings_sheet.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

class NewSaleScreen extends StatefulWidget {
  final List<SaleItemEntity>? initialItems;
  final String? initialCustomerName;
  final String? initialCustomerPhone;
  final String? initialPaymentMethod;
  final String? existingOrderId;
  const NewSaleScreen({
    super.key,
    this.initialItems,
    this.initialCustomerName,
    this.initialCustomerPhone,
    this.initialPaymentMethod,
    this.existingOrderId,
  });

  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  AppPalette get _p => context.palette;
  Color get _titleColor => _p.textPrimary;
  Color get _mutedColor => _p.textSecondary;

  Color get _borderColor => _p.border;

  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _customerNameCtrl = TextEditingController(
    text: 'Customer',
  );
  final TextEditingController _customerPhoneCtrl = TextEditingController();
  final TextEditingController _customerLocationCtrl = TextEditingController();
  late final SaleViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = SaleViewModel(
      productRepository: SaleProductRepositoryImpl(),
      saleRepository: SaleRepositoryImpl(),
      orderRepository: OrderRepositoryImpl(),
      customerRepository: CustomerRepositoryImpl(),
    );
    _viewModel.init(
      initialItems: widget.initialItems,
      initialCustomerName: widget.initialCustomerName,
      initialCustomerPhone: widget.initialCustomerPhone,
      initialPaymentMethod: widget.initialPaymentMethod,
    );
    _customerNameCtrl.text = _viewModel.customerName;
    if (widget.initialCustomerPhone != null) {
      _customerPhoneCtrl.text = widget.initialCustomerPhone!;
    }
  }

  Future<void> _submitSale() async {
    final staffName = AuthScope.userOf(context)?.fullName ?? 'Staff';
    _viewModel.setCustomerName(_customerNameCtrl.text);
    _viewModel.setCustomerPhone(_customerPhoneCtrl.text);
    _viewModel.setCustomerLocation(_customerLocationCtrl.text);
    final success = await _viewModel.submitSale(
      staffName: staffName,
      existingOrderId: widget.existingOrderId,
    );
    if (!success) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        Exception(_viewModel.errorMessage ?? 'Failed to save sale'),
      );
      return;
    }
    if (!mounted) return;

    final itemsSnapshot = List<SaleItemEntity>.from(_viewModel.items);
    final customerName = _customerNameCtrl.text;
    final customerPhone = _customerPhoneCtrl.text.isNotEmpty
        ? _customerPhoneCtrl.text
        : null;
    final customerLocation = _customerLocationCtrl.text.isNotEmpty
        ? _customerLocationCtrl.text
        : null;
    final paymentMethod = _viewModel.paymentMethod;
    final notes = _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null;
    final voucherNo = 'INV-${_viewModel.voucherRandom}';
    final orderId = widget.existingOrderId ?? 'ORD-${_viewModel.orderRandom}';
    final shop = ShopScope.shopOf(context);
    final saleArgs = ReceiptPrintService.buildArgs(
      customerName: customerName,
      customerPhone: customerPhone,
      customerLocation: customerLocation,
      staffName: staffName,
      voucherNo: voucherNo,
      orderId: orderId,
      items: itemsSnapshot,
      discountPct: _viewModel.discountPercent,
      subtotal: _viewModel.subtotal,
      discountAmt: _viewModel.discountAmount,
      totalPayable: _viewModel.totalPayable,
      paymentMethod: paymentMethod,
      notes: notes,
      shopName: shop?.name,
      shopAddress: shop?.physicalAddress,
      shopPhone: shop?.ownerInformation.phone,
      shopImage: shop?.logoUrl ?? shop?.logoData,
    );

    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _customerNameCtrl.text = 'Customer';
      _customerPhoneCtrl.clear();
      _customerLocationCtrl.clear();
      _discountCtrl.text = '0';
      _notesCtrl.clear();
    });
    _viewModel.clearCart();

    if (widget.existingOrderId != null) {
      final draft = CartStore.instance.value
          .where((c) => c.orderId == widget.existingOrderId)
          .toList();
      for (final card in draft) {
        await CartStore.instance.removeCard(card.id);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted && messenger.mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const AppMessageBanner(
                message: 'Sale saved successfully!',
                kind: AppMessageKind.success,
              ),
              backgroundColor: Colors.transparent,
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              padding: EdgeInsets.zero,
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 3),
            ),
          );
      }
      // The output runs *after* the success banner, never before it: both
      // banners share one messenger, and a print failure that landed first
      // used to be wiped out by the callback's hideCurrentSnackBar above —
      // the operator saw "saved successfully", no paper, and no explanation.
      // Both sale surfaces now share one sheet and one set of preference keys,
      // so reading them here follows whatever was picked last — Quick Sale
      // included. The sale is stored, so a print failure is only a snackbar.
      final settings = await SalePrintSettings.load();
      if (!mounted) return;
      _runOutput(saleArgs, settings);
    });
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _discountCtrl.dispose();
    _notesCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _customerLocationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (ctx, constraints) {
            final isWide = constraints.maxWidth >= 768;
            final body = _content(isWide);

            return Scaffold(backgroundColor: Colors.transparent, body: body);
          },
        );
      },
    );
  }

  /// Replaces the back chevron in the top bar. Leaving a half-entered sale is
  /// a discard rather than plain navigation, so the control says so instead of
  /// hiding behind an arrow.
  Widget _cancelButton() {
    return TextButton(
      onPressed: _cancelSale,
      style: TextButton.styleFrom(
        foregroundColor: _mutedColor,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(48, 48),
        alignment: Alignment.centerLeft,
      ),
      child: Text(
        context.l10n.t('Cancel'),
        style: TextStyle(
          fontSize: AppTypography.bodyMediumSize,
          fontWeight: FontWeight.w600,
          color: _titleColor,
        ),
      ),
    );
  }

  void _cancelSale() {
    final navigator = Navigator.of(context);
    // Unsaved items mean the draft card in Add to Cart must survive this
    // exit, and the pop result tells the caller so: true = the sale was
    // saved and the draft can be consumed, false = keep it.
    final hasUnsavedItems = _viewModel.items.isNotEmpty;
    if (hasUnsavedItems) {
      // A simple in-app snackbar, not a push: the cashier is looking at
      // the screen and only needs to be told where the products went.
      showSuccessMessage(
        context,
        context.l10n.t(
          'Sale cancelled. Your products are saved in Add to Cart.',
        ),
      );
    }
    if (navigator.canPop()) {
      navigator.pop(!hasUnsavedItems);
    } else {
      navigateToDashboard(context);
    }
  }

  Widget _content(bool isWide) {
    return SafeArea(
      child: Column(
        children: [
          AppScreenTopBar(
            title: context.l10n.t('New Sale'),
            showMenuButton: false,
            leading: _cancelButton(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: isWide ? _wideBody() : _narrowBody(),
            ),
          ),
        ],
      ),
    );
  }

  /// Phone arrangement, byte-for-byte the stack the screen always had.
  Widget _narrowBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _infoCard(),
        const SizedBox(height: 24),
        _itemsSection(),
        const SizedBox(height: 24),
        _summaryCard(),
        const SizedBox(height: 24),
        _optionalFields(),
        const SizedBox(height: 24),
        _actionButtons(),
        const SizedBox(height: 16),
        _footerActions(),
        const SizedBox(height: 24),
      ],
    );
  }

  /// Desktop/tablet arrangement: capped width, split into the working area
  /// (date, item list) on the left and the checkout column (totals, payment,
  /// notes, actions, print settings) on the right.
  Widget _wideBody() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoCard(),
                  const SizedBox(height: 24),
                  _itemsSection(),
                ],
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _summaryCard(),
                  const SizedBox(height: 24),
                  _optionalFields(),
                  const SizedBox(height: 24),
                  _actionButtons(),
                  const SizedBox(height: 16),
                  _footerActions(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard() {
    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final timeStr = _formatTime(now);
    return _card(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_today, size: 14, color: _mutedColor),
                    const SizedBox(width: 6),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: AppTypography.bodyMediumSize,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.access_time, size: 14, color: _mutedColor),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w500,
                        color: _mutedColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final parts = dt.toFormattedDateTime().split(' ');
    return '${parts[parts.length - 2]} ${parts.last}';
  }

  Widget _itemsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.t('Items'),
              style: TextStyle(
                fontSize: AppTypography.bodyLargeSize,
                fontWeight: FontWeight.w600,
                color: _titleColor,
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 12),
        if (_viewModel.items.isEmpty)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Text(
                context.l10n.t('No items added yet.'),
                style: TextStyle(color: _mutedColor, fontSize: AppTypography.bodySmallSize),
              ),
            ),
          )
        else
          ...List.generate(
            _viewModel.items.length,
            (i) => KeyedSubtree(
              key: ValueKey(
                'sale_${i}_${_viewModel.items[i].productId}_${_viewModel.items[i].size}_${_viewModel.items[i].color}',
              ),
              child: _itemRow(i),
            ),
          ),
      ],
    );
  }

  Widget _itemRow(int index) {
    final item = _viewModel.items[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: _p.cardShadow,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _p.selectionTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: item.imageUrl != null
                      ? CachedProductImage(
                          url: item.imageUrl!,
                          fit: BoxFit.cover,
                          width: 48,
                          height: 48,
                          memCacheWidth: 160,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTypography.labelMediumSize,
                        color: _titleColor,
                      ),
                    ),
                    if (item.category.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppTypography.labelSmallSize, color: _mutedColor),
                      ),
                    ],
                    if (item.size != null ||
                        (item.color?.isNotEmpty == true)) ...[
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (item.size != null && item.size != 'Regular')
                            item.size,
                          if (item.color?.isNotEmpty == true) item.color,
                        ].where((e) => e != null && e.isNotEmpty).join(' | '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppTypography.labelSmallSize, color: _mutedColor),
                      ),
                    ],
                  ],
                ),
              ),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PriceText(
                      item.unitPrice,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _qtyLabel(index),
              const Spacer(),
              Text(
                context.l10n.t('Total:'),
                style: TextStyle(fontSize: AppTypography.labelSmallSize, color: _mutedColor),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: PriceText(
                  item.subtotal,
                  style: TextStyle(
                    fontSize: AppTypography.labelMediumSize,
                    fontWeight: FontWeight.w600,
                    color: _titleColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _qtyLabel(int index) {
    final qty = _viewModel.items[index].quantity;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: _borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.l10n.t('Qty: '),
            style: TextStyle(fontSize: AppTypography.labelMediumSize, color: _mutedColor),
          ),
          Text(
            context.l10n.t('{v1}').replaceAll('{v1}', (qty).toString()),
            style: TextStyle(
              fontSize: AppTypography.bodySmallSize,
              fontWeight: FontWeight.w600,
              color: _titleColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() {
    return _card(
      child: TotalsPanel(
        padding: EdgeInsets.zero,
        itemCount: _viewModel.totalItems,
        subtotal: _viewModel.subtotal,
        discountPercent: _viewModel.discountPercent,
        discountAmount: _viewModel.discountAmount,
        totalPayable: _viewModel.totalPayable,
        discountEditor: TextField(
          controller: _discountCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            const PercentInputFormatter(),
          ],
          onChanged: (v) =>
              _viewModel.setDiscountPercent(double.tryParse(v) ?? 0),
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: AppTypography.bodySmallSize,
            fontWeight: FontWeight.w500,
            color: _titleColor,
          ),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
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
            suffixText: '%',
            suffixStyle: TextStyle(fontSize: AppTypography.labelSmallSize, color: _mutedColor),
          ),
        ),
      ),
    );
  }

  Widget _optionalFields() {
    return Column(
      children: [
        _card(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.t('Payment Method'),
                  style: TextStyle(fontSize: AppTypography.bodySmallSize, color: _mutedColor),
                ),
              ),
              Expanded(
                flex: 2,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: _borderColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _viewModel.paymentMethod,
                      isExpanded: true,
                      icon: Icon(Icons.keyboard_arrow_down, size: 18),
                      items: [
                        DropdownMenuItem(
                          value: 'Cash',
                          child: Text(context.l10n.t('Cash')),
                        ),
                        DropdownMenuItem(
                          value: 'Card',
                          child: Text(context.l10n.t('Card')),
                        ),
                        DropdownMenuItem(
                          value: 'Mobile Pay',
                          child: Text(context.l10n.t('Mobile Pay')),
                        ),
                        DropdownMenuItem(
                          value: 'Other',
                          child: Text(context.l10n.t('Other')),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) _viewModel.setPaymentMethod(v);
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.t('Notes'),
                style: TextStyle(fontSize: AppTypography.bodySmallSize, color: _mutedColor),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                maxLines: 3,
                style: TextStyle(fontSize: AppTypography.bodySmallSize, color: _titleColor),
                onChanged: (v) => _viewModel.setNotes(v),
                decoration: InputDecoration(
                  hintText: context.l10n.t('Enter notes...'),
                  hintStyle: TextStyle(color: _p.textMuted),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionButtons() {
    return Row(
      children: [
        Expanded(
          child: _outlineBtn(
            'Preview',
            Icons.visibility_outlined,
            false,
            () async {
              if (_viewModel.items.isEmpty) return;
              ShopScope.loadShop(
                context,
                shopId: AuthScope.userOf(context)?.shopId ?? '',
              );
              if (!mounted) return;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SalePreviewScreen(
                    customerName: _customerNameCtrl.text,
                    customerPhone: _customerPhoneCtrl.text.isNotEmpty
                        ? _customerPhoneCtrl.text
                        : null,
                    customerLocation: _customerLocationCtrl.text.isNotEmpty
                        ? _customerLocationCtrl.text
                        : null,
                    staffName: AuthScope.userOf(context)?.fullName ?? 'Staff',
                    voucherNo: 'INV-${_viewModel.voucherRandom}',
                    orderId: 'ORD-${_viewModel.orderRandom}',
                    dateTime: DateTime.now(),
                    items: List<SaleItemEntity>.from(_viewModel.items),
                    discountPct: _viewModel.discountPercent,
                    subtotal: _viewModel.subtotal,
                    discountAmt: _viewModel.discountAmount,
                    totalPayable: _viewModel.totalPayable,
                    paymentMethod: _viewModel.paymentMethod,
                    notes: _notesCtrl.text.isNotEmpty ? _notesCtrl.text : null,
                    shopName: ShopScope.shopOf(context)?.name,
                    shopAddress: ShopScope.shopOf(context)?.physicalAddress,
                    shopPhone: ShopScope.shopOf(
                      context,
                    )?.ownerInformation.phone,
                    shopEmail: ShopScope.shopOf(
                      context,
                    )?.ownerInformation.email,
                    shopImage:
                        ShopScope.shopOf(context)?.logoData ??
                        ShopScope.shopOf(context)?.logoUrl,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: (_viewModel.isSubmitting || _viewModel.items.isEmpty)
                ? null
                : _submitSale,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: (_viewModel.isSubmitting || _viewModel.items.isEmpty)
                    ? null
                    : const LinearGradient(
                        colors: [
                          AppColors.brandPurple,
                          AppColors.brandPurpleDark,
                        ],
                      ),
                color: (_viewModel.isSubmitting || _viewModel.items.isEmpty)
                    ? _mutedColor
                    : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_viewModel.isSubmitting)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.white,
                      size: 18,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    _viewModel.isSubmitting ? 'Saving...' : 'Sale',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: AppTypography.labelMediumSize,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _outlineBtn(
    String label,
    IconData icon,
    bool loading,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(
            color: loading ? _borderColor : AppColors.brandPurple,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.brandPurple,
                ),
              )
            else
              Icon(icon, color: AppColors.brandPurple, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: loading ? _mutedColor : AppColors.brandPurple,
                fontWeight: FontWeight.w600,
                fontSize: AppTypography.labelMediumSize,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Runs the chosen post-sale output, best-effort: whatever the setting says
  /// (share a PDF, send to Bluetooth, send over Wi-Fi) happens here, and the
  /// only response to failure is a snackbar offering the OS print dialog as
  /// the manual way out — for the thermal outputs, where a bad connection
  /// should still end with paper.
  void _runOutput(Map<String, dynamic> args, SalePrintSettings settings) async {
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

  /// Opens the shared print sheet. New Sale no longer owns a private copy of
  /// this UI: the same chooser is reachable from Quick Sale's Current Sale
  /// card, and both write the same preference keys.
  void _showPrintSettings() => PrintSettingsSheet.show(context);

  Widget _footerActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: _showPrintSettings,
          child: _footerBtn(Icons.settings_outlined, 'Print Settings'),
        ),
        Container(
          width: 1,
          height: 20,
          color: _borderColor,
          margin: const EdgeInsets.symmetric(horizontal: 20),
        ),
        GestureDetector(
          onTap: () {
            // Deliberately *not* navigateToDestination: that pops back to a
            // Sale Item screen below this one, which would throw away the
            // sale being written here. A drill-down gets its own route.
            Navigator.of(
              context,
            ).push(AppPageTransitions.fadeSlide<void>(SaleItemScreen()));
          },
          child: _footerBtn(Icons.history, 'Recent Sales'),
        ),
      ],
    );
  }

  Widget _footerBtn(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, color: _mutedColor, size: 18),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: AppTypography.labelMediumSize, color: _mutedColor)),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: _p.cardShadow,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
