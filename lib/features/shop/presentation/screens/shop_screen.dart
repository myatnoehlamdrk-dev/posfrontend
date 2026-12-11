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
import 'package:posfrontend/features/shop/presentation/widgets/shop_created_transition.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';
import 'package:posfrontend/shared/widgets/cached_product_image.dart';
import 'package:posfrontend/shared/widgets/wizard_progress_header.dart';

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
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _countryController = TextEditingController();
  final _shopSearchController = TextEditingController();
  String _searchQuery = '';
  String _searchedQuery = '';

  List<TextEditingController> get _addressControllers => [
    _addressLine1Controller,
    _addressLine2Controller,
    _cityController,
    _stateController,
    _postalCodeController,
    _countryController,
  ];

  /// The API stores one address string, so the separate address fields are
  /// joined into a single readable value while the user types.
  void _syncPhysicalAddress() {
    final parts = _addressControllers
        .map((controller) => controller.text.trim())
        .where((part) => part.isNotEmpty);
    _viewModel.setPhysicalAddress(parts.join(', '));
  }

  /// True while the picked logo is being compressed and base64-encoded. There
  /// is no upload progress to show — the bytes travel inside the create-shop
  /// payload — but the work on a camera photo is real seconds.
  bool _encodingLogo = false;

  /// Current single-input screen. Only meaningful in create mode.
  int _step = 0;
  static const int _stepCount = 4;

  /// Shown after the shop is created or linked, before registration.
  bool _showCreatedTransition = false;
  bool _createdTransitionExistingShop = false;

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
    for (final controller in _addressControllers) {
      controller.addListener(_syncPhysicalAddress);
    }
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    for (final controller in _addressControllers) {
      controller.dispose();
    }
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
    for (final controller in _addressControllers) {
      controller.clear();
    }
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
    FocusScope.of(context).unfocus();
    final success = await _viewModel.createShop();
    if (success && mounted) {
      _resetForm();
      setState(() {
        _showCreatedTransition = true;
        _createdTransitionExistingShop = false;
      });
    }
  }

  Future<void> _openRegister() async {
    if (!mounted) return;
    await Navigator.push(
      context,
      AppPageTransitions.authRegister<void>(const RegisterScreen()),
    );
    if (mounted) {
      setState(() => _showCreatedTransition = false);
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
    FocusScope.of(context).unfocus();
    await _viewModel.saveSelectedShop();
    if (mounted) {
      _resetForm();
      setState(() {
        _showCreatedTransition = true;
        _createdTransitionExistingShop = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_showCreatedTransition) {
          return ShopCreatedTransition(
            onFinished: _openRegister,
            existingShop: _createdTransitionExistingShop,
          );
        }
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
    final scheme = Theme.of(context).colorScheme;
    final t = context.l10n.t;

    return Scaffold(
      backgroundColor: _createShopWhite,
      body: SafeArea(
        child: Column(
          children: [
            WizardProgressHeader(
              current: 1,
              total: 1,
              onBack: _backToModeChoice,
              backTooltip: t('Back'),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _contentMaxWidth,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 500;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('Link your shop'),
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
                                t('Find your shop.'),
                                style: const TextStyle(
                                  color: _createShopMuted,
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                t(''),
                                style: const TextStyle(
                                  color: _createShopMuted,
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 24),
                              ..._buildExistingFlow(wide: wide),
                              if (_viewModel.errorMessage != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Text(
                                    _viewModel.errorMessage!,
                                    style: const TextStyle(
                                      color: _createShopAccent,
                                      fontSize: AppTypography.labelMediumSize,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              Center(
                                child: Text(
                                  t(''),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: _createShopMuted,
                                    fontSize: AppTypography.labelSmallSize,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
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
                  onPressed: _viewModel.isLoading || _viewModel.isLoadingShops
                      ? null
                      : _onUseExistingShop,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    disabledBackgroundColor: scheme.primary.withValues(
                      alpha: 0.40,
                    ),
                    disabledForegroundColor: scheme.onPrimary,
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
                  child: _viewModel.isLoading || _viewModel.isLoadingShops
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : Text(t('Link Shop')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateShopScreen() {
    final errors = _viewModel.fieldErrors;
    final isLastStep = _step == _stepCount - 1;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: _createShopWhite,
      body: SafeArea(
        child: Column(
          children: [
            WizardProgressHeader(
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
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                    disabledBackgroundColor: colorScheme.primary.withValues(
                      alpha: 0.40,
                    ),
                    disabledForegroundColor: colorScheme.onPrimary,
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
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: colorScheme.onPrimary,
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
      _ => _buildPhysicalAddressStep(),
    };
  }

  String _stepLabel(BuildContext context) {
    final t = context.l10n.t;
    return switch (_step) {
      0 => t('Shop Image'),
      1 => t('Shop Name'),
      2 => t('Shop Type'),
      _ => t('Physical Address'),
    };
  }

  String? get _currentValidationKey => switch (_step) {
    0 => null,
    1 => 'name',
    2 => 'type',
    _ => null,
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
        _ShopTypeDropdown(
          value: _viewModel.type,
          errorText: errors['type'],
          onChanged: _viewModel.setType,
        ),
        const SizedBox(height: 8),
        _helper(context.l10n.t('Shop, Services Center, Store or Restaurant.')),
      ],
    );
  }

  Widget _addressField({
    required TextEditingController controller,
    required String label,
    required String hint,
    String? Function(String?)? validator,
    TextInputAction textInputAction = TextInputAction.next,
    Iterable<String>? autofillHints,
  }) {
    return TextFormField(
      controller: controller,
      textInputAction: textInputAction,
      textCapitalization: TextCapitalization.words,
      autofillHints: autofillHints,
      validator: validator,
      decoration: _createShopFieldDecoration(label: label, hint: hint),
    );
  }

  Widget _buildPhysicalAddressStep() {
    final t = context.l10n.t;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 300;

        final city = _addressField(
          controller: _cityController,
          label: t('City / Township (optional)'),
          hint: t('City or township'),
          autofillHints: const [AutofillHints.addressCity],
        );
        final state = _addressField(
          controller: _stateController,
          label: t('State / Region'),
          hint: t('State or region'),
          autofillHints: const [AutofillHints.addressState],
        );
        final postal = _addressField(
          controller: _postalCodeController,
          label: t('Postal code'),
          hint: t('Postal code'),
          autofillHints: const [AutofillHints.postalCode],
        );
        final country = _addressField(
          controller: _countryController,
          label: t('Country'),
          hint: t('Country'),
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.countryName],
        );

        final fields = <Widget>[
          _addressField(
            controller: _addressLine1Controller,
            label: t('Street address (optional)'),
            hint: t('Building, street, house number'),
            autofillHints: const [AutofillHints.streetAddressLine1],
          ),
          const SizedBox(height: 14),
          _addressField(
            controller: _addressLine2Controller,
            label: t('Address line 2 (optional)'),
            hint: t('Apartment, floor, unit'),
            autofillHints: const [AutofillHints.streetAddressLine2],
          ),
          const SizedBox(height: 14),
        ];

        if (wide) {
          fields.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: city),
                const SizedBox(width: 12),
                Expanded(child: state),
              ],
            ),
          );
        } else {
          fields.addAll([city, const SizedBox(height: 14), state]);
        }

        fields.add(const SizedBox(height: 14));

        if (wide) {
          fields.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: postal),
                const SizedBox(width: 12),
                Expanded(child: country),
              ],
            ),
          );
        } else {
          fields.addAll([postal, const SizedBox(height: 14), country]);
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _createShopBorder),
          ),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: _createShopMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t('Address details (optional)'),
                        style: const TextStyle(
                          color: _createShopInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  t(
                    'Add an address so customers can find this shop. You can skip this and add it later.',
                  ),
                  style: const TextStyle(
                    color: _createShopMuted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                ...fields,
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildExistingFlow({required bool wide}) {
    final t = context.l10n.t;
    return [
      TextFormField(
        controller: _shopSearchController,
        textInputAction: TextInputAction.search,
        decoration: _createShopFieldDecoration(
          label: t('Find your shop'),
          hint: t('Search shop by name, address or owner'),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: _createShopMuted,
                  tooltip: t('Clear search'),
                  onPressed: _clearSearch,
                ),
              IconButton(
                icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                color: Theme.of(context).colorScheme.primary,
                tooltip: t('Search'),
                onPressed: _performSearch,
              ),
            ],
          ),
        ),
        onChanged: (value) => setState(() => _searchQuery = value.trim()),
        onFieldSubmitted: (_) => _performSearch(),
      ),
      const SizedBox(height: 16),
      _buildSearchBody(wide: wide),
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
                    if (shop.physicalAddress?.isNotEmpty == true) ...[
                      const SizedBox(height: 2),
                      Text(
                        shop.physicalAddress!,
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

/// A shop-type picker that drops a real menu from the field itself.
///
/// The stock [DropdownButtonFormField] overlay can be easy to miss on a tall
/// form. This picker anchors the menu to the field, matches its width, and
/// marks the current choice so the interaction reads as a native drop-down.
class _ShopTypeDropdown extends StatefulWidget {
  const _ShopTypeDropdown({
    required this.value,
    required this.errorText,
    required this.onChanged,
  });

  final String? value;
  final String? errorText;
  final ValueChanged<String?> onChanged;

  @override
  State<_ShopTypeDropdown> createState() => _ShopTypeDropdownState();
}

class _ShopTypeDropdownState extends State<_ShopTypeDropdown> {
  static const Map<String, IconData> _icons = {
    'Shop': Icons.storefront_rounded,
    'Services Center': Icons.home_repair_service_rounded,
    'Store': Icons.local_mall_rounded,
    'Restaurants': Icons.restaurant_rounded,
  };

  final MenuController _menu = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final t = context.l10n.t;
    final value = widget.value;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MenuAnchor(
              controller: _menu,
              alignmentOffset: const Offset(0, 8),
              consumeOutsideTap: true,
              useRootOverlay: true,
              animated: true,
              onOpen: () => setState(() => _open = true),
              onClose: () => setState(() => _open = false),
              style: MenuStyle(
                alignment: AlignmentDirectional.bottomStart,
                backgroundColor: const WidgetStatePropertyAll(_createShopWhite),
                surfaceTintColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                shadowColor: WidgetStatePropertyAll(
                  Colors.black.withValues(alpha: 0.10),
                ),
                elevation: const WidgetStatePropertyAll(6),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: _createShopBorder),
                  ),
                ),
                minimumSize: WidgetStatePropertyAll(Size(width, 0)),
                maximumSize: WidgetStatePropertyAll(Size(width, 340)),
              ),
              menuChildren: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                  child: Text(
                    t('Choose shop type'),
                    style: const TextStyle(
                      color: _createShopMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                for (final type in ShopTypes.values)
                  MenuItemButton(
                    onPressed: () => widget.onChanged(type),
                    leadingIcon: Icon(
                      _icons[type] ?? Icons.category_rounded,
                      size: 20,
                      color: value == type ? primary : _createShopMuted,
                    ),
                    trailingIcon: value == type
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: primary,
                          )
                        : null,
                    style: MenuItemButton.styleFrom(
                      foregroundColor: _createShopInk,
                      backgroundColor: value == type
                          ? primary.withValues(alpha: 0.08)
                          : null,
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: AlignmentDirectional.centerStart,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: value == type
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    child: Text(type),
                  ),
              ],
              builder: (context, controller, child) {
                return Semantics(
                  button: true,
                  label: value == null
                      ? t('Shop type')
                      : '${t('Shop type')}: $value',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => controller.isOpen
                        ? controller.close()
                        : controller.open(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: _createShopWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasError
                              ? _createShopAccent
                              : _open
                              ? primary
                              : _createShopBorder,
                          width: _open || hasError ? 1.6 : 1,
                        ),
                        boxShadow: _open
                            ? [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.14),
                                  blurRadius: 0,
                                  spreadRadius: 3,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _icons[value] ?? Icons.category_outlined,
                            size: 22,
                            color: value == null ? _createShopMuted : primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t('Shop type'),
                                  style: const TextStyle(
                                    color: _createShopMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  value ?? t('Select type'),
                                  style: TextStyle(
                                    color: value == null
                                        ? _createShopMuted
                                        : _createShopInk,
                                    fontSize: 15,
                                    fontWeight: value == null
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedRotation(
                            turns: _open ? 0.5 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: _open ? primary : _createShopMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (hasError) ...[
              const SizedBox(height: 6),
              Text(
                widget.errorText!,
                style: const TextStyle(
                  color: _createShopAccent,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

const _createShopWhite = Color(0xFFFFFFFF);
const _createShopInk = Color(0xFF222222);
const _createShopMuted = Color(0xFF757575);
const _createShopBorder = Color(0xFFCCCCCC);
const _createShopAccent = Color(0xFFCE1922);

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
  Widget? suffixIcon,
}) {
  final hasError = errorText != null && errorText.isNotEmpty;

  Widget? trailing;
  if (hasError || suffixIcon != null) {
    trailing = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasError) ...[
          const Icon(
            Icons.warning_amber_rounded,
            color: _createShopAccent,
            size: 20,
          ),
          if (suffixIcon != null) const SizedBox(width: 6),
        ],
        ?suffixIcon,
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
    suffixIcon: trailing,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
  );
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
