import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/core/auth/password_policy.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/features/auth/domain/usecases/register.dart';
import 'package:posfrontend/features/auth/presentation/viewmodels/register_view_model.dart';
import 'package:posfrontend/features/auth/presentation/screens/verify_account_screen.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_dimens.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_input_decoration.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';
import 'package:posfrontend/shared/widgets/wizard_progress_header.dart';
import 'package:mm_nrc_kit/mm_nrc_kit.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _socialController = TextEditingController();
  final _addressController = TextEditingController();
  final _billingController = TextEditingController();
  final _dobController = TextEditingController();

  late final RegisterViewModel _viewModel;

  /// Whether the password field hides its contents.
  bool _obscurePassword = true;

  /// True when the account is being attached to a shop that already exists on
  /// the server (the shop wizard's "Link Shop?" path). Those sign-ups wait for
  /// approval, so the form says so before the user commits.
  bool get _isLinkingExistingShop => (_viewModel.shop?.id ?? '').isNotEmpty;

  /// Which of the three wizard steps is showing.
  int _step = 0;

  static const int _stepCount = 3;

  bool get _isFirstStep => _step == 0;
  bool get _isLastStep => _step == _stepCount - 1;

  @override
  void initState() {
    super.initState();
    _viewModel = RegisterViewModel(
      registerUseCase: getIt<RegisterUseCase>(),
      shopRepository: getIt(),
    );
    _viewModel.loadShop();

    _nameController.addListener(() => _viewModel.setName(_nameController.text));
    _emailController.addListener(
      () => _viewModel.setEmail(_emailController.text),
    );
    _passwordController.addListener(
      () => _viewModel.setPassword(_passwordController.text),
    );
    _phoneController.addListener(
      () => _viewModel.setPhone(_phoneController.text),
    );
    _socialController.addListener(
      () => _viewModel.setSocial(_socialController.text),
    );
    _addressController.addListener(
      () => _viewModel.setAddress(_addressController.text),
    );
    _billingController.addListener(
      () => _viewModel.setBillingWay(_billingController.text),
    );
    _dobController.addListener(() => _viewModel.setDob(_dobController.text));
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _socialController.dispose();
    _addressController.dispose();
    _billingController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  /// The only way back. Wired to the header's back button *and* to the Android
  /// system back gesture via [PopScope], so the two can never disagree about
  /// where back goes — which is the usual failure when a wizard has its own
  /// back button on some routes and not others.
  void _goBack() {
    FocusScope.of(context).unfocus();
    if (_isFirstStep) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step--);
  }

  /// Gates each advance on the step being left, so the user is told what is
  /// missing before the page changes rather than after.
  void _goToNextStep() {
    final ok = switch (_step) {
      0 => _viewModel.validateUserInfoStep(),
      1 => _viewModel.validateDetailStep(),
      _ => _viewModel.validateShopStep(),
    };
    if (!ok) return;
    FocusScope.of(context).unfocus();
    setState(() => _step++);
  }

  Future<void> _onRegister() async {
    final navigator = Navigator.of(context);
    final wasLinkingExistingShop = _isLinkingExistingShop;
    final success = await _viewModel.register();
    if (success && mounted) {
      // Created shops are owned by this registrant and need no approval. Only
      // linked-shop registrations can still be pending shop-owner approval.
      final membershipPending =
          _viewModel.user?.membershipStatus.toLowerCase().trim() == 'pending';
      final pendingApproval = wasLinkingExistingShop && membershipPending;
      // Same route as the rest of the auth chain. A plain MaterialPageRoute
      // here came in with the platform's default motion while Back left with
      // this one, so the hand-off into verification looked like an instant
      // swap.
      navigator.pushReplacement(
        AppPageTransitions.authRegister<void>(
          VerifyAccountScreen(
            email: _viewModel.email,
            // register already mailed the code -- a second send here is what
            // put two verification emails in the inbox on every sign-up.
            sendOnOpen: false,
            pendingApproval: pendingApproval,
            fromRegister: true,
            name: _viewModel.name,
          ),
        ),
      );
    }
  }

  Widget _formLabel(String text) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Text(
        context.l10n.t(text),
        style: TextStyle(
          color: p.textPrimary,
          fontSize: AppTypography.bodySmallSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _optionalLabel(String text) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: p.textPrimary,
          fontSize: AppTypography.bodySmallSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _helperText(String text) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: TextStyle(
          color: p.textMuted,
          fontSize: AppTypography.labelSmallSize,
        ),
      ),
    );
  }

  /// The fields for one wizard step, grouped without the old card chrome.
  ///
  /// The create-shop wizard draws its fields directly on the page; matching
  /// that here keeps the two flows visually continuous.
  Widget _sectionCard({required List<Widget> children}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  // ---------------------------------------------------------------- steps

  Widget _buildUserInfoStep(Map<String, String?> errors) {
    return _sectionCard(
      children: [
        _formLabel('Full name'),
        TextFormField(
          controller: _nameController,
          textInputAction: TextInputAction.next,
          decoration: appInputDecoration(
            context,
            icon: Icons.person_outline,
            hint: context.l10n.t('Enter your full name'),
            errorText: errors['name'],
          ),
        ),
        const SizedBox(height: 16),
        _formLabel('Email'),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: appInputDecoration(
            context,
            icon: Icons.email_outlined,
            hint: context.l10n.t('Enter your email address'),
            errorText: errors['email'],
          ),
        ),
        const SizedBox(height: 16),
        _formLabel('Password'),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          decoration:
              appInputDecoration(
                context,
                icon: Icons.lock_outline,
                hint: context.l10n.t('Create a password'),
                errorText: errors['password'],
                suffixIcon: IconButton(
                  tooltip: 'Toggle password visibility',
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: context.palette.textMuted,
                  ),
                ),
              ).copyWith(
                helperText: context.l10n.t(
                  'Enter at least ${PasswordPolicy.minLength} characters.',
                ),
                helperStyle: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: AppTypography.labelSmallSize,
                ),
              ),
        ),
      ],
    );
  }

  /// The widest step, so the one that most needs pairing.
  ///
  /// Date of birth sits beside gender and phone beside social. Both pairs are
  /// genuinely side by side in meaning — one is a date, one is a category; one
  /// is a number, one is a handle — so pairing them reads as grouping rather
  /// than as saving space.
  Widget _buildUserDetailStep() {
    // The NRC field shows the server's format error, so it needs the same
    // field-error map the shop step passes in.
    final errors = _viewModel.fieldErrors;
    final p = context.palette;

    final dob = [
      _optionalLabel('Date of Birth'),
      _DobFields(controller: _dobController),
    ];

    final gender = [
      _RegisterDropdown(
        value: _viewModel.gender,
        label: 'Gender',
        hint: 'Select gender',
        leadingIcon: Icons.wc_outlined,
        options: [
          _RegisterDropdownOption(
            value: 'Male',
            label: 'Male',
            icon: Icons.male_rounded,
          ),
          _RegisterDropdownOption(
            value: 'Female',
            label: 'Female',
            icon: Icons.female_rounded,
          ),
          _RegisterDropdownOption(
            value: 'Other',
            label: 'Other',
            icon: Icons.transgender_rounded,
          ),
        ],
        onChanged: _viewModel.setGender,
      ),
    ];

    final phone = [
      _optionalLabel('Phone'),
      _PhoneNumberField(controller: _phoneController),
    ];

    final social = [
      _optionalLabel('Social'),
      TextFormField(
        controller: _socialController,
        textInputAction: TextInputAction.next,
        decoration: appInputDecoration(
          context,
          icon: Icons.chat_outlined,
          hint: context.l10n.t('Social (e.g. Telegram, Viber)'),
        ),
      ),
    ];

    final address = [
      _optionalLabel('User Address'),
      TextFormField(
        controller: _addressController,
        maxLines: 3,
        decoration: appInputDecoration(
          context,
          icon: Icons.location_on_outlined,
          hint: context.l10n.t('Enter user address'),
        ),
      ),
    ];

    final nrc = [
      // The standard Myanmar NRC picker (mm_nrc_kit), English labels: pick
      // the state, township, citizenship letter and 6-digit serial; it
      // composes the API string (12/MAKANA(N)123456) itself. The tile shows
      // its own "NRC Number" title, so no label is repeated above it.
      NRCField(
        language: NrcLanguage.english,
        backgroundColor: p.surfaceAlt,
        borderColor: p.border,
        borderWidth: 1,
        borderRadius: AppRadius.md,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        leadingTitleColor: p.textMuted,
        leadingTitleFontSize: AppTypography.bodySmallSize,
        trailingTitleFontSize: AppTypography.bodySmallSize,
        pickerItemColor: p.textPrimary,
        onCompleted: (value) => _viewModel.setNrc(value ?? ''),
        onChanged: (value) => _viewModel.setNrc(value ?? ''),
      ),
      if (errors['nrc'] != null) ...[
        const SizedBox(height: 6),
        Text(
          errors['nrc']!,
          style: TextStyle(
            fontSize: AppTypography.labelSmallSize,
            color: p.dangerFg,
          ),
        ),
      ],
    ];

    // One field per row: the form column is login-width now, so pairing would
    // squeeze each input to roughly 200px and undo the compact column.
    final children = [
      _helperText(''),
      const SizedBox(height: 10),
      ...dob,
      const SizedBox(height: 16),
      ...gender,
      const SizedBox(height: 16),
      ...phone,
      const SizedBox(height: 16),
      ...social,
      const SizedBox(height: 16),
      ...address,
      const SizedBox(height: 16),
      ...nrc,
    ];

    return _sectionCard(children: children);
  }

  Widget _buildShopInfoStep(Map<String, String?> errors) {
    final billing = [
      _formLabel('Service Fee Method'),
      TextFormField(
        controller: _billingController,
        decoration: appInputDecoration(
          context,
          icon: Icons.payment_outlined,
          hint: context.l10n.t('e.g. Cash, Bank Transfer, Mobile Payment'),
          errorText: errors['billingWay'],
        ),
      ),
      _helperText(
        'Choose how you’d like to pay any service fees. You can update this later.',
      ),
    ];

    // One field per row, matching the login-width form column.
    final children = [...billing];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _currentShopCard(),
        const SizedBox(height: 16),
        _sectionCard(children: children),
      ],
    );
  }

  /// Read-only summary of the shop created on the previous screen. Present so
  /// the account is visibly being attached to a real shop rather than a name
  /// the user typed two screens ago and cannot now check.
  Widget _currentShopCard() {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.chipBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.store_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.l10n.t('Current Shop'),
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: AppTypography.bodyLargeSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border.all(color: p.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.store_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _viewModel.shopName ?? 'No shop created yet',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _viewModel.shopName != null
                          ? p.textPrimary
                          : p.textMuted,
                      fontSize: AppTypography.bodySmallSize,
                    ),
                  ),
                ),
                if (_viewModel.shopType != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.selectionTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _viewModel.shopType!,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: AppTypography.labelSmallSize,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_isLinkingExistingShop) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.chipBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_clock_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.t(
                        'The shop owner must approve your request before you can sign in.',
                      ),
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppTypography.labelMediumSize,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ----------------------------------------------------------- navigation

  String _stepTitle(BuildContext context) {
    final t = context.l10n.t;
    return switch (_step) {
      0 => t('Your account'),
      1 => t('Your details'),
      _ => t('Service fee'),
    };
  }

  String _stepSubtitle(BuildContext context) {
    final t = context.l10n.t;
    return switch (_step) {
      0 => t('Create your account to open the till in minutes.'),
      1 => t(
        'Everything in this step is optional. Share only what feels relevant to you.',
      ),
      _ => t(
        'Choose how service fees should be paid. You can update this later.',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.t;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final errors = _viewModel.fieldErrors;

        return PopScope(
          // Past the first step the system gesture steps back instead of
          // leaving the form, so a half-filled registration is never lost to a
          // stray back swipe.
          canPop: _isFirstStep,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _goBack();
          },
          child: Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: Column(
                children: [
                  WizardProgressHeader(
                    current: _step + 1,
                    total: _stepCount,
                    onBack: _goBack,
                    backTooltip: t('Back'),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _stepTitle(context),
                                  style: const TextStyle(
                                    color: Color(0xFF222222),
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    height: 1.12,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _stepSubtitle(context),
                                  style: const TextStyle(
                                    color: Color(0xFF757575),
                                    fontSize: 15,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                AnimatedSwitcher(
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
                                    child: switch (_step) {
                                      0 => _buildUserInfoStep(errors),
                                      1 => _buildUserDetailStep(),
                                      _ => _buildShopInfoStep(errors),
                                    },
                                  ),
                                ),
                                if (_viewModel.errorMessage != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 16),
                                    child: Text(
                                      _viewModel.errorMessage!,
                                      style: const TextStyle(
                                        color: Color(0xFFCE1922),
                                        fontSize: AppTypography.labelMediumSize,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                    child: AuthPrimaryButton(
                      label: _isLastStep ? t('Register') : t('Continue'),
                      onPressed: _isLastStep ? _onRegister : _goToNextStep,
                      loading: _viewModel.isLoading,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RegisterDropdownOption {
  const _RegisterDropdownOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final String value;
  final String label;
  final IconData? icon;
}

/// Modern anchored drop-down matching the shop-type picker in Create Shop.
class _RegisterDropdown extends StatefulWidget {
  const _RegisterDropdown({
    required this.value,
    required this.label,
    required this.hint,
    required this.options,
    required this.onChanged,
    this.leadingIcon,
  });

  final String? value;
  final String label;
  final String hint;
  final List<_RegisterDropdownOption> options;
  final ValueChanged<String?> onChanged;
  final IconData? leadingIcon;

  @override
  State<_RegisterDropdown> createState() => _RegisterDropdownState();
}

class _RegisterDropdownState extends State<_RegisterDropdown> {
  final _menu = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final primary = p.primary;
    final value = widget.value;
    final t = context.l10n.t;

    _RegisterDropdownOption? selected;
    for (final option in widget.options) {
      if (option.value == value) {
        selected = option;
        break;
      }
    }

    final valueLabel = selected?.label ?? value;
    final valueIcon = selected?.icon ?? widget.leadingIcon;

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
                backgroundColor: WidgetStatePropertyAll(p.surface),
                surfaceTintColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                shadowColor: WidgetStatePropertyAll(
                  p.cardShadow.withValues(alpha: 0.18),
                ),
                elevation: const WidgetStatePropertyAll(8),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: p.border),
                  ),
                ),
                minimumSize: WidgetStatePropertyAll(Size(width, 0)),
                maximumSize: WidgetStatePropertyAll(Size(width, 340)),
              ),
              menuChildren: [
                for (final option in widget.options)
                  MenuItemButton(
                    onPressed: () => widget.onChanged(option.value),
                    leadingIcon: option.icon == null
                        ? null
                        : Icon(
                            option.icon,
                            size: 20,
                            color: value == option.value
                                ? primary
                                : p.textMuted,
                          ),
                    trailingIcon: value == option.value
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: primary,
                          )
                        : null,
                    style: MenuItemButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      backgroundColor: value == option.value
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
                        fontWeight: value == option.value
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              builder: (context, controller, child) {
                return Semantics(
                  button: true,
                  label: valueLabel == null
                      ? t(widget.label)
                      : '${t(widget.label)}: $valueLabel',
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
                        color: p.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _open ? primary : p.border,
                          width: _open ? 1.5 : 1,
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
                          if (valueIcon != null) ...[
                            Icon(
                              valueIcon,
                              size: 21,
                              color: value == null ? p.textMuted : primary,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t(widget.label),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  valueLabel ?? t(widget.hint),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: value == null
                                        ? p.textMuted
                                        : p.textPrimary,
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
                              color: _open ? primary : p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// Date of birth split into separate day, month and year drop-downs.
///
/// The selected parts are emitted together as the `YYYY-MM-DD` string the
/// registration API expects. Incomplete or empty selections emit an empty
/// string, which keeps date of birth optional.
class _DobFields extends StatefulWidget {
  const _DobFields({required this.controller});

  final TextEditingController controller;

  @override
  State<_DobFields> createState() => _DobFieldsState();
}

class _DobFieldsState extends State<_DobFields> {
  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  int? _day;
  int? _month;
  int? _year;

  @override
  void initState() {
    super.initState();
    final raw = widget.controller.text.trim();
    final parts = raw.split('-');
    if (parts.length == 3) {
      _year = int.tryParse(parts[0]);
      _month = int.tryParse(parts[1]);
      _day = int.tryParse(parts[2]);
      _clampDay();
    }
  }

  int get _maxDay {
    if (_month == null || _year == null) return 31;
    return DateTime(_year!, _month! + 1, 0).day;
  }

  void _clampDay() {
    if (_day != null && _day! > _maxDay) {
      _day = _maxDay;
    }
  }

  void _emit() {
    if (_day == null || _month == null || _year == null) {
      widget.controller.text = '';
      return;
    }
    final month = _month!.toString().padLeft(2, '0');
    final day = _day!.toString().padLeft(2, '0');
    widget.controller.text = '$_year-$month-$day';
  }

  void _setDay(int? value) {
    setState(() {
      _day = value;
      _clampDay();
    });
    _emit();
  }

  void _setMonth(int? value) {
    setState(() {
      _month = value;
      _clampDay();
    });
    _emit();
  }

  void _setYear(int? value) {
    setState(() {
      _year = value;
      _clampDay();
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.t;
    final currentYear = DateTime.now().year;
    final years = [for (var y = currentYear; y >= 1950; y--) y];

    final day = _RegisterDropdown(
      value: _day?.toString(),
      label: t('Day'),
      hint: t('Day'),
      options: [
        for (var d = 1; d <= _maxDay; d++)
          _RegisterDropdownOption(value: d.toString(), label: d.toString()),
      ],
      onChanged: (value) => _setDay(value == null ? null : int.tryParse(value)),
    );

    final month = _RegisterDropdown(
      value: _month?.toString(),
      label: t('Month'),
      hint: t('Month'),
      options: [
        for (var m = 1; m <= 12; m++)
          _RegisterDropdownOption(
            value: m.toString(),
            label: _monthNames[m - 1],
          ),
      ],
      onChanged: (value) =>
          _setMonth(value == null ? null : int.tryParse(value)),
    );

    final year = _RegisterDropdown(
      value: _year?.toString(),
      label: t('Year'),
      hint: t('Year'),
      options: [
        for (final y in years)
          _RegisterDropdownOption(value: y.toString(), label: y.toString()),
      ],
      onChanged: (value) =>
          _setYear(value == null ? null : int.tryParse(value)),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: day),
        const SizedBox(width: 8),
        Expanded(child: month),
        const SizedBox(width: 8),
        Expanded(child: year),
      ],
    );
  }
}

/// Phone number with a `+95` / `09` prefix choice.
///
/// Keeps the output as a plain phone string, but makes Myanmar's international
/// `+95` and local `09` styles explicit and saves remembering which to type.
class _PhoneNumberField extends StatefulWidget {
  const _PhoneNumberField({required this.controller});

  final TextEditingController controller;

  @override
  State<_PhoneNumberField> createState() => _PhoneNumberFieldState();
}

class _PhoneNumberFieldState extends State<_PhoneNumberField> {
  late final TextEditingController _numberController;
  String _prefix = '+95';

  @override
  void initState() {
    super.initState();
    final raw = widget.controller.text.trim();
    if (raw.startsWith('09')) {
      _prefix = '09';
    } else {
      _prefix = '+95';
    }
    _numberController = TextEditingController(text: raw);
    _numberController.addListener(_emit);
    // `_emit` rewrites `widget.controller`, not `_numberController`, so there is
    // no listener loop.
  }

  @override
  void dispose() {
    _numberController.removeListener(_emit);
    _numberController.dispose();
    super.dispose();
  }

  String _compose(String prefix, String number) {
    final trimmed = number.trim();
    if (trimmed.isEmpty) return '';

    // If a full local or international number was pasted, don't prepend twice.
    if (trimmed.startsWith('+95') ||
        trimmed.startsWith('95') ||
        trimmed.startsWith('09')) {
      return trimmed;
    }
    return '$prefix$trimmed';
  }

  void _emit() {
    final trimmed = _numberController.text.trim();
    if (trimmed.isEmpty) {
      widget.controller.text = '';
      return;
    }
    widget.controller.text = _compose(_prefix, trimmed);
  }

  void _setPrefix(String? value) {
    setState(() {
      _prefix = value ?? '+95';
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.l10n.t;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          child: Center(
            child: DropdownButton<String>(
              value: _prefix,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              underline: const SizedBox.shrink(),
              icon: const Icon(Icons.arrow_drop_down, size: 20),
              items: const [
                DropdownMenuItem(value: '+95', child: Text('+95')),
                DropdownMenuItem(value: '09', child: Text('09')),
              ],
              onChanged: _setPrefix,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _numberController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: appInputDecoration(
              context,
              icon: Icons.phone_outlined,
              hint: t('Phone number'),
            ),
          ),
        ),
      ],
    );
  }
}
