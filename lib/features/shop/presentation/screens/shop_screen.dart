import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:posfrontend/core/utils/image_compressor.dart';
import 'package:posfrontend/features/auth/presentation/screens/register_screen.dart';
import 'package:posfrontend/features/shop/data/repositories/shop_api_repository_impl.dart';
import 'package:posfrontend/features/shop/data/repositories/shop_local_repository_impl.dart';
import 'package:posfrontend/features/shop/domain/entities/shop.dart'
    as old_shop;
import 'package:posfrontend/features/shop/domain/entities/shop_types.dart';
import 'package:posfrontend/features/shop/presentation/viewmodels/shop_view_model.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';
import 'package:posfrontend/shared/widgets/cached_product_image.dart';

/// Shop onboarding: create a new shop or attach an existing one.
///
/// Rebuilt on the same visual language as sign-in and recovery — white page,
/// soft fields, one gradient action — and stripped back to what the flow
/// actually needs:
///
///  * no separate app bar. The title lives in the page, under the same back
///    affordance as the rest of the auth flow, so the screen no longer looks
///    like a settings page bolted onto the login.
///  * no boxed "Shop Info" / "Owner Info" tiles. The step rail already says
///    where you are; a border around the fields only added height.
///  * no oversized 260pt upload banner. A logo is a small square, so it gets a
///    compact picker row that leaves the fields above the fold.
///  * the "Create Shop? / Link Shop?" segmented buttons lost their question
///    marks; they are choices, not questions.
///
/// Behaviour is unchanged: same view model, same two-step gate, same calls.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  static const double _contentMaxWidth = 560;

  late final ShopViewModel _viewModel;
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  final _shopNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _ownerEmailController = TextEditingController();
  final _ownerPhoneController = TextEditingController();
  final _shopSearchController = TextEditingController();
  String _searchQuery = '';
  String _searchedQuery = '';

  /// True while the picked logo is being compressed and base64-encoded. There
  /// is no upload progress to show — the bytes travel inside the create-shop
  /// payload — but the work on a camera photo is real seconds.
  bool _encodingLogo = false;

  /// Which half of the wizard is showing. Only meaningful in create mode.
  int _step = 0;
  static const int _stepCount = 2;

  bool get _isFirstStep => _step == 0;

  @override
  void initState() {
    super.initState();
    _viewModel = ShopViewModel(
      localRepository: ShopLocalRepositoryImpl(),
      apiRepository: ShopApiRepositoryImpl(),
    );

    _shopNameController.addListener(
      () => _viewModel.setName(_shopNameController.text),
    );
    _addressController.addListener(
      () => _viewModel.setPhysicalAddress(_addressController.text),
    );
    _ownerNameController.addListener(
      () => _viewModel.setOwnerName(_ownerNameController.text),
    );
    _ownerEmailController.addListener(
      () => _viewModel.setOwnerEmail(_ownerEmailController.text),
    );
    _ownerPhoneController.addListener(
      () => _viewModel.setOwnerPhone(_ownerPhoneController.text),
    );
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _addressController.dispose();
    _ownerNameController.dispose();
    _ownerEmailController.dispose();
    _ownerPhoneController.dispose();
    _shopSearchController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_encodingLogo) return;
    final xfile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 85,
    );
    if (xfile == null) return;
    if (!mounted) return;
    setState(() => _encodingLogo = true);
    try {
      final compressed = await compressImage(xfile);
      if (!mounted) return;
      // Logo travels base64-encoded in the create-shop payload, so every byte
      // here costs 1.33 on the wire — compress before encoding.
      _viewModel.setLogo(base64Encode(compressed.bytes));
    } finally {
      if (mounted) setState(() => _encodingLogo = false);
    }
  }

  void _resetForm() {
    _shopNameController.clear();
    _addressController.clear();
    _ownerNameController.clear();
    _ownerEmailController.clear();
    _ownerPhoneController.clear();
    _shopSearchController.clear();
    _searchQuery = '';
    _searchedQuery = '';
    setState(() => _step = 0);
    _viewModel.reset();
  }

  /// Gates step 2 on step 1's fields only, so the user is told what is missing
  /// before the page changes rather than after.
  void _goToNextStep() {
    if (!_viewModel.validateShopStep()) return;
    FocusScope.of(context).unfocus();
    setState(() => _step = 1);
  }

  void _goBackStep() {
    FocusScope.of(context).unfocus();
    setState(() => _step = 0);
  }

  Future<void> _onCreateShop() async {
    final success = await _viewModel.createShop();
    if (success && mounted) {
      _resetForm();
      Navigator.push(
        context,
        AppPageTransitions.authRegister<void>(const RegisterScreen()),
      );
    }
  }

  Future<void> _refresh() {
    if (_viewModel.mode == 'existing') {
      final query = _searchedQuery;
      return _viewModel.loadShops(query: query.isEmpty ? null : query);
    }
    return Future.value();
  }

  void _performSearch() {
    final query = _searchQuery;
    if (query.isEmpty) return;
    _searchedQuery = query;
    _viewModel.loadShops(query: query);
  }

  void _clearSearch() {
    _shopSearchController.clear();
    _searchedQuery = '';
    _searchQuery = '';
    _viewModel.clearShops();
  }

  Future<void> _onUseExistingShop() async {
    if (_viewModel.selectedOldShop == null) {
      _viewModel.setError('Please select a shop to continue.');
      return;
    }
    await _viewModel.saveSelectedShop();
    if (mounted) {
      _resetForm();
      Navigator.push(
        context,
        AppPageTransitions.authRegister<void>(const RegisterScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final tone = AuthFlowTone.of(context);
        final creating = _viewModel.mode == 'create';

        return PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) _viewModel.reset();
          },
          child: AuthFlowScaffold(
            maxWidth: _contentMaxWidth,
            onRefresh: creating ? null : _refresh,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 500;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthHeading(
                      badge: creating
                          ? Icons.storefront_rounded
                          : Icons.link_rounded,
                      title: creating
                          ? context.l10n.t('Set up your shop')
                          : context.l10n.t('Link your shop'),
                      script: creating
                          ? context.l10n.t('Your shop starts with you.')
                          : context.l10n.t('Find your shop.'),
                      subtitle: creating
                          ? context.l10n.t(
                              'Two short steps: the shop, then the owner.',
                            )
                          : context.l10n.t(
                              'Search for a shop you already run, then continue.',
                            ),
                    ),
                    const SizedBox(height: 20),
                    _ModeSwitch(
                      value: _viewModel.mode,
                      onChanged: (mode) {
                        FocusScope.of(context).unfocus();
                        _viewModel.setMode(mode);
                      },
                    ),
                    const SizedBox(height: 20),
                    if (creating)
                      ..._buildCreateFlow(wide: wide)
                    else
                      ..._buildExistingFlow(wide: wide),
                    if (_viewModel.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      AuthErrorBanner(message: _viewModel.errorMessage!),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      creating
                          ? context.l10n.t(
                              'You can change these details later in Settings.',
                            )
                          : context.l10n.t(
                              'Only shops registered to your account appear here.',
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tone.muted,
                        fontSize: AppTypography.labelSmallSize,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildCreateFlow({required bool wide}) {
    final errors = _viewModel.fieldErrors;
    return [
      AuthStepBar(
        current: _step + 1,
        total: _stepCount,
        label: _isFirstStep
            ? context.l10n.t('Shop Info')
            : context.l10n.t('Owner Info'),
      ),
      const SizedBox(height: 16),
      Form(
        key: _formKey,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey(_step),
            child: _isFirstStep
                ? _buildShopStep(errors, wide: wide)
                : _buildOwnerStep(errors, wide: wide),
          ),
        ),
      ),
      const SizedBox(height: 20),
      _buildActions(),
    ];
  }

  Widget _buildShopStep(Map<String, String?> errors, {required bool wide}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LogoPicker(
          logoData: _viewModel.logoData,
          logoUrl: _viewModel.logoUrl,
          busy: _encodingLogo,
          onTap: _pickImage,
        ),
        const SizedBox(height: 18),
        TextFormField(
          controller: _shopNameController,
          textInputAction: TextInputAction.next,
          decoration: authFieldDecoration(
            context,
            icon: Icons.store_outlined,
            hint: context.l10n.t('Enter shop name'),
            errorText: errors['name'],
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _viewModel.type,
          isExpanded: true,
          decoration:
              authFieldDecoration(
                context,
                icon: Icons.category_outlined,
                hint: context.l10n.t('Select type'),
                errorText: errors['type'],
              ).copyWith(
                suffixIcon: Icon(
                  Icons.expand_more_rounded,
                  color: AuthFlowTone.of(context).muted,
                ),
              ),
          items: ShopTypes.values
              .map((type) => DropdownMenuItem(value: type, child: Text(type)))
              .toList(),
          onChanged: (value) => _viewModel.setType(value),
        ),
        const SizedBox(height: 8),
        _helper(context.l10n.t('Shop, Services Center, Store or Restaurant.')),
        const SizedBox(height: 12),
        TextFormField(
          controller: _addressController,
          maxLines: 3,
          decoration: authFieldDecoration(
            context,
            hint: context.l10n.t('Enter physical address'),
            errorText: errors['physicalAddress'],
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerStep(Map<String, String?> errors, {required bool wide}) {
    final name = TextFormField(
      controller: _ownerNameController,
      textInputAction: TextInputAction.next,
      decoration: authFieldDecoration(
        context,
        icon: Icons.person_outline_rounded,
        hint: context.l10n.t("Enter owner's name"),
        errorText: errors['ownerName'],
      ),
    );

    final email = TextFormField(
      controller: _ownerEmailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      decoration: authFieldDecoration(
        context,
        icon: Icons.mail_outline_rounded,
        hint: context.l10n.t("Enter owner's email"),
        errorText: errors['ownerEmail'],
      ),
    );

    final phone = TextFormField(
      controller: _ownerPhoneController,
      keyboardType: TextInputType.phone,
      decoration: authFieldDecoration(
        context,
        icon: Icons.phone_outlined,
        hint: context.l10n.t("Enter owner's phone number"),
        errorText: errors['ownerPhone'],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        name,
        const SizedBox(height: 12),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: email),
              const SizedBox(width: 14),
              Expanded(flex: 2, child: phone),
            ],
          )
        else ...[
          email,
          const SizedBox(height: 14),
          phone,
        ],
        const SizedBox(height: 8),
        _helper(
          context.l10n.t('We use these only to reach you about this shop.'),
        ),
      ],
    );
  }

  Widget _buildActions() {
    final primary = AuthPrimaryButton(
      label: _isFirstStep
          ? context.l10n.t('Continue')
          : context.l10n.t('Create Shop'),
      loading: _viewModel.isLoading,
      onPressed: _isFirstStep ? _goToNextStep : _onCreateShop,
    );

    if (_isFirstStep) return primary;

    return Row(
      children: [
        TextButton(
          onPressed: _viewModel.isLoading ? null : _goBackStep,
          style: TextButton.styleFrom(
            foregroundColor: AuthFlowTone.of(context).muted,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: Text(context.l10n.t('Back')),
        ),
        const SizedBox(width: 8),
        Expanded(child: primary),
      ],
    );
  }

  List<Widget> _buildExistingFlow({required bool wide}) {
    return [
      TextField(
        controller: _shopSearchController,
        textInputAction: TextInputAction.search,
        decoration: authFieldDecoration(
          context,
          icon: Icons.search_rounded,
          hint: context.l10n.t('Search shop by name, address or owner'),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: context.l10n.t('Clear search'),
                  onPressed: _clearSearch,
                ),
              IconButton(
                icon: Icon(
                  Icons.arrow_forward_rounded,
                  size: 20,
                  color: AuthFlowTone.of(context).primary,
                ),
                tooltip: context.l10n.t('Search'),
                onPressed: _performSearch,
              ),
            ],
          ),
        ),
        onChanged: (value) => setState(() => _searchQuery = value.trim()),
        onSubmitted: (_) => _performSearch(),
      ),
      const SizedBox(height: 16),
      _buildSearchBody(wide: wide),
      const SizedBox(height: 20),
      AuthPrimaryButton(
        label: context.l10n.t('Continue'),
        loading: _viewModel.isLoading || _viewModel.isLoadingShops,
        onPressed: _onUseExistingShop,
      ),
    ];
  }

  Widget _buildSearchBody({required bool wide}) {
    if (_searchedQuery.isEmpty) {
      return _searchHint(
        context.l10n.t('Type above, then press search to find your shop.'),
      );
    }
    if (_viewModel.isLoadingShops && _viewModel.shops.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_viewModel.shops.isEmpty) {
      return _searchHint(context.l10n.t('No shops match your search.'));
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _viewModel.shops.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: wide ? 2 : 1,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 74,
      ),
      itemBuilder: (context, index) {
        final shop = _viewModel.shops[index];
        final selected = _viewModel.selectedOldShop?.id == shop.id;
        return _shopResultTile(shop, selected);
      },
    );
  }

  Widget _searchHint(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: AuthFlowTone.of(context).muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AuthFlowTone.of(context).muted,
                fontSize: AppTypography.bodySmallSize,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shopResultTile(old_shop.Shop shop, bool selected) {
    final tone = AuthFlowTone.of(context);
    return Material(
      color: selected ? tone.tint : tone.fill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _viewModel.selectExistingShop(shop),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? tone.primary : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tone.isDark ? tone.page : Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.storefront_outlined,
                  size: 20,
                  color: tone.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tone.ink,
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (shop.physicalAddress.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        shop.physicalAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tone.muted,
                          fontSize: AppTypography.labelSmallSize,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, size: 20, color: tone.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _helper(String text) {
    return Text(
      text,
      style: TextStyle(
        color: AuthFlowTone.of(context).muted,
        fontSize: AppTypography.labelSmallSize,
        height: 1.4,
      ),
    );
  }
}

/// Two choices on one track. Deliberately not [SegmentedButton]: its Material
/// default draws a hard divider and fills the selected half with the theme's
/// secondary container, which read as a filter control rather than as "pick one
/// of these two paths".
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tone.fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tone.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _option(
              context,
              tone,
              mode: 'create',
              icon: Icons.add_business_outlined,
              label: context.l10n.t('Create Shop'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _option(
              context,
              tone,
              mode: 'existing',
              icon: Icons.link_rounded,
              label: context.l10n.t('Link Shop'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(
    BuildContext context,
    AuthFlowTone tone, {
    required String mode,
    required IconData icon,
    required String label,
  }) {
    final selected = value == mode;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 46,
          decoration: BoxDecoration(
            color: selected ? tone.tint : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? tone.primary.withValues(alpha: 0.22)
                  : Colors.transparent,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: tone.primary.withValues(alpha: 0.10),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: selected ? tone.primary : tone.muted),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? tone.primary : tone.muted,
                    fontSize: AppTypography.labelMediumSize,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact logo row: a tappable surface with a square preview instead of the
/// 260pt upload banner this form used to reserve for a 1:1 image.
class _LogoPicker extends StatelessWidget {
  const _LogoPicker({
    required this.logoData,
    required this.logoUrl,
    required this.busy,
    required this.onTap,
  });

  final String? logoData;
  final String? logoUrl;
  final bool busy;
  final VoidCallback onTap;

  bool get _hasLogo =>
      (logoData != null && logoData!.isNotEmpty) ||
      (logoUrl != null && logoUrl!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);

    return Material(
      color: tone.fill,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tone.border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: busy
                      ? Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: tone.primary,
                            ),
                          ),
                        )
                      : _preview(tone),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.t('Shop Image'),
                      style: TextStyle(
                        color: tone.ink,
                        fontSize: AppTypography.labelMediumSize,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _hasLogo
                          ? context.l10n.t('Tap to replace photo')
                          : context.l10n.t('Tap to upload a square logo'),
                      maxLines: 2,
                      style: TextStyle(
                        color: tone.muted,
                        fontSize: AppTypography.labelSmallSize,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                _hasLogo
                    ? Icons.edit_outlined
                    : Icons.add_photo_alternate_outlined,
                size: 20,
                color: tone.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(AuthFlowTone tone) {
    if (logoData != null && logoData!.isNotEmpty) {
      return Image.memory(
        base64Decode(logoData!),
        fit: BoxFit.cover,
        cacheWidth: 256,
      );
    }
    if (logoUrl != null && logoUrl!.isNotEmpty) {
      return CachedProductImage(
        url: logoUrl!,
        memCacheWidth: 256,
        errorWidget: _placeholder(tone),
      );
    }
    return _placeholder(tone);
  }

  Widget _placeholder(AuthFlowTone tone) {
    return ColoredBox(
      color: tone.isDark ? tone.page : Colors.white,
      child: Icon(Icons.storefront_rounded, size: 26, color: tone.primary),
    );
  }
}
