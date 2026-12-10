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
import 'package:posfrontend/features/shop/presentation/widgets/fun_mode_choice.dart';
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

  /// Current single-input screen. Only meaningful in create mode.
  int _step = 0;
  static const int _stepCount = 7;

  bool get _isFirstStep => _step == 0;

  /// Wizard phase: step one asks "Create shop or link shop?"; only after the
  /// user picks does the chosen path (create steps vs link search) show.
  bool _modeChosen = false;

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
    if (_encodingLogo || !mounted) return;
    FocusScope.of(context).unfocus();

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(context.l10n.t('Choose from photo library')),
                onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
              ),
              ListTile(
                title: Text(context.l10n.t('Take a photo')),
                onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return;

    await _pickImageFrom(source);
  }

  Future<void> _pickImageFrom(ImageSource source) async {
    if (_encodingLogo || !mounted) return;

    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 85,
      );
    } catch (error) {
      debugPrint('Shop logo picking failed: $error');
      _showImageInputError();
      return;
    }

    // Cancelling a picker is normal, not an error.
    if (picked == null || !mounted) return;

    setState(() => _encodingLogo = true);
    try {
      final compressed = await compressImage(picked);
      if (!mounted) return;
      // Logo travels base64-encoded in the create-shop payload, so every byte
      // here costs 1.33 on the wire — compress before encoding.
      _viewModel.setLogo(base64Encode(compressed.bytes));
    } catch (error) {
      debugPrint('Shop logo processing failed: $error');
      _showImageInputError();
    } finally {
      if (mounted) setState(() => _encodingLogo = false);
    }
  }

  void _showImageInputError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.t(
            'Could not add that photo. Please choose another image.',
          ),
        ),
      ),
    );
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
    _modeChosen = false;
    setState(() => _step = 0);
    _viewModel.reset();
  }

  void _selectMode(String mode) {
    FocusScope.of(context).unfocus();
    _viewModel.setMode(mode);
  }

  void _chooseMode(String mode) {
    FocusScope.of(context).unfocus();
    setState(() {
      _viewModel.setMode(mode);
      _modeChosen = true;
      _step = 0;
    });
  }

  void _backToModeChoice() {
    FocusScope.of(context).unfocus();
    setState(() {
      _modeChosen = false;
      _step = 0;
    });
    _viewModel.clearShops();
  }

  /// Validate only the current input; later screens are checked when reached.
  void _goToNextStep() {
    final validationKey = _currentValidationKey;
    if (validationKey != null && !_viewModel.validateField(validationKey)) {
      return;
    }
    if (validationKey == null) {
      _viewModel.clearAllFieldErrors();
    }
    FocusScope.of(context).unfocus();
    setState(() => _step++);
  }

  void _goBackStep() {
    FocusScope.of(context).unfocus();
    setState(() => _step--);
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
        final creating = _viewModel.mode == 'create';

        return PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) _viewModel.reset();
          },
          child: !_modeChosen
              ? ShopFunModeChoice(
                  value: _viewModel.mode,
                  onModeChanged: _selectMode,
                  onContinue: () => _chooseMode(_viewModel.mode),
                  onBack: () {
                    FocusScope.of(context).unfocus();
                    Navigator.maybePop(context);
                  },
                  createShopLabel: context.l10n.t('Create Shop'),
                  linkShopLabel: context.l10n.t('Link Shop'),
                  continueLabel: context.l10n.t('Continue'),
                  backLabel: context.l10n.t('Back'),
                )
              : creating
              ? _buildCreateShopScreen()
              : _buildLinkShopScreen(),
        );
      },
    );
  }

  Widget _buildLinkShopScreen() {
    final tone = AuthFlowTone.of(context);
    return AuthFlowScaffold(
      maxWidth: _contentMaxWidth,
      onRefresh: _refresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 500;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeading(
                badge: Icons.link_rounded,
                title: context.l10n.t('Link your shop'),
                script: context.l10n.t('Find your shop.'),
                subtitle: context.l10n.t(
                  'Search for a shop you already run, then continue.',
                ),
              ),
              const SizedBox(height: 20),
              ..._buildExistingFlow(wide: wide),
              if (_viewModel.errorMessage != null) ...[
                const SizedBox(height: 16),
                AuthErrorBanner(message: _viewModel.errorMessage!),
              ],
              const SizedBox(height: 20),
              Text(
                context.l10n.t(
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
    );
  }

  Widget _buildCreateShopScreen() {
    final errors = _viewModel.fieldErrors;
    final isLastStep = _step == _stepCount - 1;

    return Scaffold(
      backgroundColor: _createShopWhite,
      body: SafeArea(
        child: Column(
          children: [
            _CreateShopTopBar(
              current: _step + 1,
              total: _stepCount,
              onBack: _isFirstStep ? _backToModeChoice : _goBackStep,
              backTooltip: context.l10n.t('Back'),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _stepLabel(context),
                          style: const TextStyle(
                            color: _createShopInk,
                            fontFamily: 'Nunito',
                            fontFamilyFallback: [
                              'NotoSansMyanmar',
                              'NotoSansThai',
                            ],
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.12,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.l10n.t(
                            'One small step at a time. You can update anything later.',
                          ),
                          style: const TextStyle(
                            color: _createShopMuted,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Form(
                          key: _formKey,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0.025, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey(_step),
                              child: _buildCurrentStep(errors),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: _viewModel.isLoading
                      ? null
                      : (isLastStep ? _onCreateShop : _goToNextStep),
                  style: FilledButton.styleFrom(
                    backgroundColor: _createShopInk,
                    foregroundColor: _createShopWhite,
                    disabledBackgroundColor: _createShopDisabled,
                    disabledForegroundColor: _createShopWhite,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  child: _viewModel.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: _createShopWhite,
                          ),
                        )
                      : Text(
                          isLastStep
                              ? context.l10n.t('Create Shop')
                              : context.l10n.t('Continue'),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStep(Map<String, String?> errors) {
    return switch (_step) {
      0 => _buildLogoStep(),
      1 => _buildShopNameStep(errors),
      2 => _buildShopTypeStep(errors),
      3 => _buildPhysicalAddressStep(errors),
      4 => _buildOwnerNameStep(errors),
      5 => _buildOwnerEmailStep(errors),
      _ => _buildOwnerPhoneStep(errors),
    };
  }

  String _stepLabel(BuildContext context) {
    final t = context.l10n.t;
    return switch (_step) {
      0 => t('Shop Image'),
      1 => t('Shop Name'),
      2 => t('Shop Type'),
      3 => t('Physical Address'),
      4 => t('Owner Name'),
      5 => t('Owner Email'),
      _ => t('Owner Phone'),
    };
  }

  String? get _currentValidationKey => switch (_step) {
    0 => null,
    1 => 'name',
    2 => 'type',
    3 => 'physicalAddress',
    4 => 'ownerName',
    5 => 'ownerEmail',
    _ => 'ownerPhone',
  };

  Widget _buildLogoStep() {
    return _LogoPicker(
      logoData: _viewModel.logoData,
      logoUrl: _viewModel.logoUrl,
      busy: _encodingLogo,
      onTap: _pickImage,
    );
  }

  Widget _buildShopNameStep(Map<String, String?> errors) {
    return TextFormField(
      controller: _shopNameController,
      textInputAction: TextInputAction.done,
      autofocus: true,
      decoration: _createShopFieldDecoration(
        label: context.l10n.t('Shop name'),
        hint: context.l10n.t('Enter shop name'),
        errorText: errors['name'],
      ),
    );
  }

  Widget _buildShopTypeStep(Map<String, String?> errors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _viewModel.type,
          isExpanded: true,
          autofocus: true,
          decoration: _createShopFieldDecoration(
            label: context.l10n.t('Shop type'),
            hint: context.l10n.t('Select type'),
            errorText: errors['type'],
            trailingIcon: const Icon(
              Icons.expand_more_rounded,
              color: _createShopMuted,
              size: 20,
            ),
          ),
          items: ShopTypes.values
              .map((type) => DropdownMenuItem(value: type, child: Text(type)))
              .toList(),
          onChanged: (value) => _viewModel.setType(value),
        ),
        const SizedBox(height: 8),
        _helper(context.l10n.t('Shop, Services Center, Store or Restaurant.')),
      ],
    );
  }

  Widget _buildPhysicalAddressStep(Map<String, String?> errors) {
    return TextFormField(
      controller: _addressController,
      maxLines: 3,
      autofocus: true,
      decoration: _createShopFieldDecoration(
        label: context.l10n.t('Physical address'),
        hint: context.l10n.t('Enter physical address'),
        errorText: errors['physicalAddress'],
      ),
    );
  }

  Widget _buildOwnerNameStep(Map<String, String?> errors) {
    return TextFormField(
      controller: _ownerNameController,
      textInputAction: TextInputAction.done,
      autofocus: true,
      decoration: _createShopFieldDecoration(
        label: context.l10n.t('Owner name'),
        hint: context.l10n.t("Enter owner's name"),
        errorText: errors['ownerName'],
      ),
    );
  }

  Widget _buildOwnerEmailStep(Map<String, String?> errors) {
    return TextFormField(
      controller: _ownerEmailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      autofocus: true,
      decoration: _createShopFieldDecoration(
        label: context.l10n.t('Owner email'),
        hint: context.l10n.t("Enter owner's email"),
        errorText: errors['ownerEmail'],
      ),
    );
  }

  Widget _buildOwnerPhoneStep(Map<String, String?> errors) {
    return TextFormField(
      controller: _ownerPhoneController,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofocus: true,
      decoration: _createShopFieldDecoration(
        label: context.l10n.t('Owner phone'),
        hint: context.l10n.t("Enter owner's phone number"),
        errorText: errors['ownerPhone'],
      ),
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
      Row(
        children: [
          TextButton(
            onPressed: _viewModel.isLoading || _viewModel.isLoadingShops
                ? null
                : _backToModeChoice,
            style: TextButton.styleFrom(
              foregroundColor: AuthFlowTone.of(context).muted,
              minimumSize: const Size(0, 54),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: Text(context.l10n.t('Back')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AuthPrimaryButton(
              label: context.l10n.t('Continue'),
              loading: _viewModel.isLoading || _viewModel.isLoadingShops,
              onPressed: _onUseExistingShop,
            ),
          ),
        ],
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
      style: const TextStyle(
        color: _createShopMuted,
        fontSize: 12,
        height: 1.4,
      ),
    );
  }
}

const _createShopWhite = Color(0xFFFFFFFF);
const _createShopInk = Color(0xFF222222);
const _createShopMuted = Color(0xFF757575);
const _createShopBorder = Color(0xFFCCCCCC);
const _createShopDisabled = Color(0xFFD8D8D8);
const _createShopAccent = Color(0xFFCE1922);
const _createShopSuccess = Color(0xFF1B873F);

OutlineInputBorder _createShopOutline(Color color, [double width = 1]) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color, width: width),
  );
}

InputDecoration _createShopFieldDecoration({
  required String label,
  String? hint,
  String? errorText,
  Widget? trailingIcon,
}) {
  final hasError = errorText != null && errorText.isNotEmpty;
  Widget? suffixIcon;
  if (hasError || trailingIcon != null) {
    suffixIcon = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasError) ...[
          const Icon(
            Icons.warning_amber_rounded,
            color: _createShopAccent,
            size: 20,
          ),
          if (trailingIcon != null) const SizedBox(width: 6),
        ],
        if (trailingIcon != null) trailingIcon,
      ],
    );
  }

  return InputDecoration(
    labelText: label,
    hintText: hint,
    errorText: errorText,
    filled: true,
    fillColor: _createShopWhite,
    floatingLabelBehavior: FloatingLabelBehavior.auto,
    border: _createShopOutline(_createShopBorder),
    enabledBorder: _createShopOutline(_createShopBorder),
    focusedBorder: _createShopOutline(_createShopInk, 1.4),
    errorBorder: _createShopOutline(_createShopAccent),
    focusedErrorBorder: _createShopOutline(_createShopAccent, 1.4),
    disabledBorder: _createShopOutline(_createShopBorder),
    hintStyle: const TextStyle(color: _createShopMuted, fontSize: 15),
    labelStyle: const TextStyle(color: _createShopMuted, fontSize: 15),
    floatingLabelStyle: const TextStyle(color: _createShopMuted, fontSize: 13),
    errorStyle: const TextStyle(
      color: _createShopAccent,
      fontSize: 12,
      height: 1.3,
    ),
    errorMaxLines: 2,
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  );
}

class _CreateShopTopBar extends StatelessWidget {
  const _CreateShopTopBar({
    required this.current,
    required this.total,
    required this.onBack,
    required this.backTooltip,
  });

  final int current;
  final int total;
  final VoidCallback onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : current / total;
    final complete = current >= total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onBack,
                child: Semantics(
                  button: true,
                  label: backTooltip,
                  child: const Icon(
                    Icons.chevron_left_rounded,
                    color: _createShopInk,
                    size: 25,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value.clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: _createShopBorder,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    _createShopAccent,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            height: 44,
            child: complete
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: _createShopSuccess,
                    size: 22,
                  )
                : const SizedBox.shrink(),
          ),
        ],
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
      color: _createShopWhite,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _createShopBorder),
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
                              color: _createShopInk,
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
                      style: const TextStyle(
                        color: _createShopInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _hasLogo
                          ? context.l10n.t('Tap to replace photo')
                          : context.l10n.t('Tap to upload a square logo'),
                      maxLines: 2,
                      style: const TextStyle(
                        color: _createShopMuted,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(AuthFlowTone tone) {
    if (logoData != null && logoData!.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(logoData!),
          fit: BoxFit.cover,
          cacheWidth: 256,
          errorBuilder: (_, _, _) => _placeholder(tone),
        );
      } catch (_) {
        return _placeholder(tone);
      }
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
      child: const SizedBox.expand(),
    );
  }
}
