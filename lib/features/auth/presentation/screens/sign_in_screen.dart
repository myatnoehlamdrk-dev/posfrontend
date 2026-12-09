import 'dart:async';

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/core/auth/session_store.dart';
import 'package:posfrontend/features/auth/domain/entities/login_result.dart';
import 'package:posfrontend/features/auth/domain/usecases/login.dart';
import 'package:posfrontend/features/auth/presentation/viewmodels/login_view_model.dart';
import 'package:posfrontend/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:posfrontend/features/auth/presentation/screens/pending_approval_screen.dart';
import 'package:posfrontend/features/auth/presentation/screens/verify_account_screen.dart';
import 'package:posfrontend/features/auth/data/models/login_response.dart';
import 'package:posfrontend/features/shop/presentation/screens/shop_screen.dart';
import 'package:posfrontend/shared/widgets/app_drawer.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';
import 'package:posfrontend/shared/widgets/shop_scope.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A complete, responsive SmartPOS sign-in screen.
///
/// SmartPOS's backend accepts email + password. Google / Apple controls are
/// present in the visual hierarchy but report that provider configuration is
/// unavailable rather than pretending to have authenticated. Sign up opens the
/// existing SmartPOS registration flow.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const _page = Colors.white;
  static const _primary = Color(0xFF7B4CE2);
  static const _primaryButton = Color(0xFF8658EA);
  static const _primaryButtonDeep = Color(0xFF7342DF);
  static const _ink = Color(0xFF14142B);
  static const _muted = Color(0xFF6E7191);
  static const _inputFill = Color(0xFFF5F6FA);
  static const _border = Color(0xFFD9DBE9);
  static const _borderFocused = Color(0xFF7B4CE2);
  static const _divider = Color(0xFFE4E6EF);
  static const _checkBorder = Color(0xFFC5C7D8);
  static const _rememberedEmailKey = 'smart_pos_remembered_email';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final LoginViewModel _viewModel;
  bool _obscurePassword = true;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    _viewModel = LoginViewModel(loginUseCase: getIt<LoginUseCase>());

    _emailController.addListener(
      () => _viewModel.setEmail(_emailController.text),
    );
    _passwordController.addListener(
      () => _viewModel.setPassword(_passwordController.text),
    );

    _restoreRememberedEmail();
  }

  Future<void> _restoreRememberedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final remembered = prefs.getString(_rememberedEmailKey)?.trim() ?? '';
      if (remembered.isEmpty || !mounted) return;
      _emailController.text = remembered;
      _viewModel.setEmail(remembered);
    } catch (_) {
      // Remembered email is a convenience; sign-in must still work.
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_viewModel.isLoading) return;
    final locallyValid = _formKey.currentState?.validate() ?? false;
    if (!locallyValid) return;

    final result = await _viewModel.login();
    if (!mounted) return;

    // The credentials were accepted but the shop has not approved the account.
    // Push (do not replace) the approval screen so Back returns to the login
    // form with the credentials still filled in. No session is cached here.
    final pending = _viewModel.pendingRequest;
    if (pending != null) {
      await Navigator.push(
        context,
        AppPageTransitions.fadeSlide<void>(
          PendingApprovalScreen(
            viewModel: _viewModel,
            request: pending,
            onSignedIn: _finishLogin,
          ),
        ),
      );
      return;
    }

    if (result == null) return;
    await _finishLogin(result);
  }

  /// Session persistence + navigation after a successful sign-in. Shared by
  /// the login form and the pending screen's "Try again", so an approval that
  /// lands while the user is on the other screen starts exactly the same
  /// session as an ordinary login.
  Future<void> _finishLogin(LoginResult result) async {
    final loginResponse = LoginResponse(
      id: result.user.id,
      fullName: result.user.fullName,
      email: result.user.email,
      accessToken: result.accessToken,
      tokenType: 'Bearer',
      shopId: result.user.shopId,
      role: result.user.role,
      membershipStatus: result.user.membershipStatus,
    );

    // Cache the five profile fields and start the idle clock, so the next
    // cold start can reach the dashboard without a round trip — and so the
    // session expires if the app is left idle for five days.
    await SessionStore.save({
      'id': result.user.id,
      'fullName': result.user.fullName,
      'email': result.user.email,
      'shopId': result.user.shopId,
      'role': result.user.role,
      'membershipStatus': result.user.membershipStatus,
    }, result.accessToken);

    await _persistRememberedEmail(result.user.email);

    if (!mounted) return;

    AuthScope.updateUserOf(context, loginResponse);
    ShopScope.loadShop(context, shopId: result.user.shopId);
    showSuccessSnackBar(context, 'Login successful');
    // Replaces this login route rather than stacking: the tracker then knows
    // the dashboard by name, so Back and the drawer can return to *this*
    // instance later instead of building a second one.
    navigateToDestination(context, DrawerDestination.dashboard, replace: true);
  }

  Future<void> _persistRememberedEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString(_rememberedEmailKey, email.trim());
      } else {
        await prefs.remove(_rememberedEmailKey);
      }
    } catch (_) {
      // Remembered email is optional and must not block a successful sign-in.
    }
  }

  void _openSignUp() {
    Navigator.push(
      context,
      AppPageTransitions.authRegister<void>(const ShopScreen()),
    );
  }

  void _openForgotPassword() {
    Navigator.push(
      context,
      AppPageTransitions.authSmooth<void>(const ForgotPasswordScreen()),
    );
  }

  void _showSocialUnavailable(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$provider sign-in isn’t configured in this SmartPOS build.',
        ),
      ),
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email address is required';
    final valid = RegExp(
      r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
    ).hasMatch(email);
    return valid ? null : 'Enter a valid email address';
  }

  String? _validatePassword(String? value) {
    return (value == null || value.isEmpty) ? 'Password is required' : null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final insets = MediaQuery.paddingOf(context);
        return Scaffold(
          backgroundColor: _page,
          // The status bar is transparent (see main.dart's
          // SystemUiOverlayStyle), so the hero is laid out outside the
          // SafeArea and its icon grid bleeds to the top edge of the screen.
          // Everything below the hero still respects the insets.
          body: LayoutBuilder(
            builder: (context, constraints) {
              // Measured against the inset-aware height so the hero keeps the
              // same visual size once the status bar strip is added to it.
              final safeHeight =
                  constraints.maxHeight - insets.top - insets.bottom;
              final compact = safeHeight < 700;
              final headerHeight =
                  (safeHeight * 0.36).clamp(compact ? 200.0 : 230.0, 340.0) +
                  insets.top;

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _PosHeaderShowcase(
                          height: headerHeight,
                          topInset: insets.top,
                        ),
                        SafeArea(
                          top: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ColoredBox(
                                color: _page,
                                child: const SizedBox(height: 22),
                              ),
                              ColoredBox(
                                color: _page,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    context.l10n.t('Welcome back'),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: AppTypography.displaySmallSize,
                                      fontWeight: FontWeight.w800,
                                      color: _ink,
                                      letterSpacing: -0.5,
                                      fontFamilyFallback: [
                                        'NotoSansMyanmar',
                                        'NotoSansThai',
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: Text(
                                  context.l10n.t('Sign in to manage your shop'),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: const TextStyle(
                                    // Script face for the tagline. Its x-height
                                    // is much smaller than Poppins', so it is
                                    // set a few steps larger to keep the same
                                    // optical size as the line it replaces.
                                    fontFamily: 'DancingScript',
                                    fontSize: AppTypography.bodyMediumSize + 4,
                                    fontWeight: FontWeight.w700,
                                    color: _muted,
                                    // The string is translated; Burmese and
                                    // Thai must not fall back to tofu.
                                    fontFamilyFallback: [
                                      'NotoSansMyanmar',
                                      'NotoSansThai',
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: _buildForm(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildForm() {
    final errors = _viewModel.fieldErrors;

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FormFieldShell(
            height: 54,
            child: TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: _validateEmail,
              decoration: _inputDecoration(
                icon: Icons.mail_outline_rounded,
                hint: context.l10n.t('Email address'),
                errorText: errors['email'],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _FormFieldShell(
            height: 54,
            child: TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              autofillHints: const [AutofillHints.password],
              validator: _validatePassword,
              decoration:
                  _inputDecoration(
                    icon: Icons.lock_outline_rounded,
                    hint: context.l10n.t('Password'),
                    errorText: errors['password'],
                  ).copyWith(
                    suffixIcon: IconButton(
                      tooltip: 'Toggle password visibility',
                      onPressed: () => setState(() {
                        _obscurePassword = !_obscurePassword;
                      }),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 42,
                        minHeight: 42,
                      ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: _muted,
                        size: 20,
                      ),
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 14),
          _RememberMeRow(
            value: _rememberMe,
            onChanged: (value) => setState(() => _rememberMe = value),
            onForgotPassword: _openForgotPassword,
          ),
          const SizedBox(height: 22),
          _PrimarySignInButton(
            loading: _viewModel.isLoading,
            onPressed: _submit,
          ),
          if (_viewModel.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildError(_viewModel.errorMessage!),
            ),
          const SizedBox(height: 22),
          const _OrSignInWithDivider(),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _SocialButton(
                  label: 'Google',
                  icon: _GoogleIcon(),
                  onPressed: () => _showSocialUnavailable('Google'),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _SocialButton(
                  label: 'Apple',
                  icon: const Icon(Icons.apple, size: 22, color: Colors.black),
                  onPressed: () => _showSocialUnavailable('Apple'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                "Don't have an account? ",
                style: TextStyle(
                  fontSize: AppTypography.labelMediumSize,
                  color: _muted,
                  fontWeight: FontWeight.w400,
                ),
              ),
              GestureDetector(
                onTap: _openSignUp,
                child: const Text(
                  'Sign up',
                  style: TextStyle(
                    fontSize: AppTypography.labelMediumSize,
                    color: _primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required IconData icon,
    required String hint,
    String? errorText,
  }) {
    const borderRadius = BorderRadius.all(Radius.circular(14));
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: _muted,
        fontSize: AppTypography.labelMediumSize,
      ),
      errorText: errorText,
      errorStyle: const TextStyle(fontSize: AppTypography.labelSmallSize),
      errorMaxLines: 1,
      prefixIcon: Icon(icon, color: _muted, size: 20),
      filled: true,
      fillColor: _inputFill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _border, width: 1),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _border, width: 1),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: _borderFocused, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Color(0xFFE26D7A)),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Color(0xFFE26D7A), width: 1.5),
      ),
    );
  }

  Widget _buildError(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF4C4CB)),
      ),
      child: Column(
        children: [
          Text(
            message,
            style: const TextStyle(
              color: _ink,
              fontSize: AppTypography.labelSmallSize,
            ),
            textAlign: TextAlign.center,
          ),
          if (message.contains('verify'))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  AppPageTransitions.authSmooth<void>(
                    VerifyAccountScreen(email: _emailController.text),
                  ),
                ),
                child: const Text(
                  'Verify Email',
                  style: TextStyle(
                    color: _primary,
                    fontSize: AppTypography.labelMediumSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FormFieldShell extends StatelessWidget {
  const _FormFieldShell({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: child,
    );
  }
}

class _RememberMeRow extends StatelessWidget {
  const _RememberMeRow({
    required this.value,
    required this.onChanged,
    required this.onForgotPassword,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RoundedCheckBox(value: value),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Remember me',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.labelMediumSize,
                      fontWeight: FontWeight.w500,
                      color: _SignInScreenState._ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: onForgotPassword,
          style: TextButton.styleFrom(
            foregroundColor: _SignInScreenState._primary,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(
              fontSize: AppTypography.labelMediumSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(
            context.l10n.t('Forgot password?'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _RoundedCheckBox extends StatelessWidget {
  const _RoundedCheckBox({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: value ? _SignInScreenState._primary : Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: value
              ? _SignInScreenState._primary
              : _SignInScreenState._checkBorder,
          width: 1.5,
        ),
      ),
      child: value
          ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
          : null,
    );
  }
}

class _PrimarySignInButton extends StatelessWidget {
  const _PrimarySignInButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              _SignInScreenState._primaryButton,
              _SignInScreenState._primaryButtonDeep,
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _SignInScreenState._primary.withValues(alpha: 0.20),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.2,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.t('Sign in'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppTypography.bodyMediumSize,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
        ),
      ),
    );
  }
}

class _OrSignInWithDivider extends StatelessWidget {
  const _OrSignInWithDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Divider(color: _SignInScreenState._divider, thickness: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            context.l10n.t('Or sign in with'),
            style: const TextStyle(
              fontSize: AppTypography.labelMediumSize,
              color: _SignInScreenState._muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const Expanded(
          child: Divider(color: _SignInScreenState._divider, thickness: 1),
        ),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: _SignInScreenState._ink,
          side: const BorderSide(color: _SignInScreenState._border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                context.l10n.t(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AppTypography.labelMediumSize,
                  fontWeight: FontWeight.w600,
                  color: _SignInScreenState._ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Drawn rather than shipped as an asset: the four-colour G is pure
    // geometry, so it stays sharp at any size and costs no bytes.
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  /// The real Google "G": the four outlined paths from the 48x48 artwork that
  /// Google ships with its Sign in with Google button, in blue / red / yellow
  /// / green clockwise order.
  ///
  /// These are filled outlines, not four arcs on a circle. The arcs this
  /// painter used to draw could not reproduce the flat cuts where the badge
  /// meets the bar, the squared-off top-right tail, or the varying stroke
  /// weight, which is why it read as a generic "G" rather than Google's.
  static final List<(Color, Path)> _segments = [
    (
      const Color(0xFF4285F4), // blue: bottom-right arc + the crossbar
      Path()
        ..moveTo(46.98, 24.55)
        ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
        ..lineTo(24, 20)
        ..lineTo(24, 29.02)
        ..lineTo(36.94, 29.02)
        ..cubicTo(36.36, 31.98, 34.68, 34.5, 32.16, 36.2)
        ..lineTo(39.89, 42.2)
        ..cubicTo(44.4, 38.02, 46.98, 31.84, 46.98, 24.55)
        ..close(),
    ),
    (
      const Color(0xFFEA4335), // red: the top arc
      Path()
        ..moveTo(24, 9.5)
        ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
        ..lineTo(40.06, 6.25)
        ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
        ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
        ..lineTo(10.54, 19.41)
        ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
        ..close(),
    ),
    (
      const Color(0xFFFBBC05), // yellow: the left arc
      Path()
        ..moveTo(10.53, 28.59)
        ..cubicTo(10.05, 27.14, 9.77, 25.6, 9.77, 24)
        ..cubicTo(9.77, 22.4, 10.04, 20.86, 10.53, 19.41)
        ..lineTo(2.55, 13.22)
        ..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)
        ..cubicTo(0, 27.88, 0.92, 31.54, 2.56, 34.78)
        ..lineTo(10.53, 28.59)
        ..close(),
    ),
    (
      const Color(0xFF34A853), // green: the bottom arc
      Path()
        ..moveTo(24, 48)
        ..cubicTo(30.48, 48, 35.93, 45.87, 39.89, 42.19)
        ..lineTo(32.16, 36.19)
        ..cubicTo(30.01, 37.64, 27.24, 38.49, 24, 38.49)
        ..cubicTo(17.74, 38.49, 12.43, 34.27, 10.53, 28.58)
        ..lineTo(2.55, 34.77)
        ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
        ..close(),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    for (final (color, path) in _segments) {
      canvas.drawPath(path, Paint()..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PosHeaderShowcase extends StatelessWidget {
  const _PosHeaderShowcase({required this.height, required this.topInset});

  final double height;

  /// Height of the status bar. The grid runs behind it; the branding row is
  /// pushed below it so it stays clear of the system icons.
  final double topInset;

  /// Keeps the grid's columns the same width they had as an inset hero, while
  /// letting it run to the top and bottom edges of the header.
  static const _gridPadding = EdgeInsets.symmetric(horizontal: 20);

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The ambient blobs and the grid are one decorative layer, so both
          // fade out at the top and bottom together. Masking only the grid
          // would leave the blobs ending on a hard line where the header
          // stops, and the logo has to stay outside the mask to remain crisp.
          Positioned.fill(
            child: IgnorePointer(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                // One mask fades the grid into the page at both ends, so the
                // hero has no hard edge at the top (where the grid now starts
                // at the screen edge) or at the bottom.
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [
                    Colors.transparent,
                    Colors.black,
                    Colors.black,
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.25, 0.75, 1.0],
                ).createShader(bounds),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const _ShopifyHeroBackground(),
                    Padding(
                      padding: _gridPadding,
                      child: ClipRect(child: _StaggeredPosGrid()),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Branding is rendered last and contains no fade or scrim, so it
          // remains sharp above the moving grid.
          Positioned(
            left: 20 + insets.left,
            right: 20 + insets.right,
            top: topInset + 12,
            child: SizedBox(height: 48, child: Center(child: _BrandGroup())),
          ),
        ],
      ),
    );
  }
}

class _AnimatedGradientLogo extends StatefulWidget {
  const _AnimatedGradientLogo();

  @override
  State<_AnimatedGradientLogo> createState() => _AnimatedGradientLogoState();
}

class _AnimatedGradientLogoState extends State<_AnimatedGradientLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final amount = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + amount * 0.45, -1 + amount * 0.25),
              end: Alignment(1 - amount * 0.45, 1 - amount * 0.25),
              colors: const [
                _SignInScreenState._primary,
                _SignInScreenState._primaryButtonDeep,
              ],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 20,
          ),
        );
      },
    );
  }
}

class _BrandGroup extends StatelessWidget {
  const _BrandGroup();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AnimatedGradientLogo(),
        const SizedBox(width: 10),
        const Flexible(
          child: Text(
            'SmartPOS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.titleSmallSize,
              fontWeight: FontWeight.w800,
              color: _SignInScreenState._ink,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _StaggeredPosGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const gap = 14.0;
    return Row(
      children: [
        Expanded(
          child: _InfiniteColumn(
            columnIndex: 0,
            reverse: false,
            pixelsPerSecond: 22,
            tiles: const [
              _ShowcaseTile(
                color: Color(0xFFF9EEF2),
                iconColor: Color(0xFFD9A8B5),
                icon: Icons.storefront_rounded,
                iconSize: 56,
              ),
              _ShowcaseTile(
                color: Color(0xFFEFE9FA),
                iconColor: Color(0xFF7B4CE2),
                icon: Icons.qr_code_scanner_rounded,
              ),
              _ShowcaseTile(
                color: Color(0xFFF7F1F5),
                iconColor: Color(0xFFCBB5C1),
                icon: Icons.shopping_cart_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(width: gap),
        Expanded(
          child: _InfiniteColumn(
            columnIndex: 1,
            reverse: true,
            pixelsPerSecond: 14,
            tiles: const [
              _ShowcaseTile(
                color: Color(0xFFE6F1FC),
                iconColor: Color(0xFF669ACC),
                icon: Icons.print_rounded,
              ),
              _ShowcaseTile(
                color: Color(0xFFFDF2D8),
                iconColor: Color(0xFFD3A94B),
                icon: Icons.shopping_bag_rounded,
                secondaryIcon: Icons.card_giftcard_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(width: gap),
        Expanded(
          child: _InfiniteColumn(
            columnIndex: 2,
            reverse: false,
            pixelsPerSecond: 19,
            tiles: const [
              _ShowcaseTile(
                color: Color(0xFFFDF0E6),
                iconColor: Color(0xFFE2B28D),
                icon: Icons.receipt_long_rounded,
              ),
              _ShowcaseTile(
                color: Color(0xFFE5F6EE),
                iconColor: Color(0xFF6BB68E),
                icon: Icons.point_of_sale_rounded,
              ),
              _ShowcaseTile(
                color: Color(0xFFFBEEF4),
                iconColor: Color(0xFFD7A7B9),
                icon: Icons.payments_rounded,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShowcaseTile {
  const _ShowcaseTile({
    required this.color,
    required this.iconColor,
    required this.icon,
    this.secondaryIcon,
    this.iconSize = 56,
  });

  final Color color;
  final Color iconColor;
  final IconData icon;
  final IconData? secondaryIcon;
  final double iconSize;
}

class _InfiniteColumn extends StatefulWidget {
  const _InfiniteColumn({
    required this.columnIndex,
    required this.tiles,
    required this.pixelsPerSecond,
    required this.reverse,
  });

  final int columnIndex;
  final List<_ShowcaseTile> tiles;
  final double pixelsPerSecond;
  final bool reverse;

  @override
  State<_InfiniteColumn> createState() => _InfiniteColumnState();
}

class _InfiniteColumnState extends State<_InfiniteColumn>
    with SingleTickerProviderStateMixin {
  static const gap = 14.0;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  late final ScrollController _scrollController = ScrollController();
  DateTime _lastTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock.addListener(_advance);
    _clock.repeat();
  }

  void _advance() {
    final now = DateTime.now();
    final elapsed = now.difference(_lastTick).inMicroseconds / 1000000;
    _lastTick = now;
    if (!_scrollController.hasClients || elapsed <= 0 || elapsed > 0.1) return;
    final next = _scrollController.offset + widget.pixelsPerSecond * elapsed;
    _scrollController.jumpTo(next);
  }

  @override
  void dispose() {
    _clock
      ..removeListener(_advance)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ListView.builder(
        controller: _scrollController,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        reverse: widget.reverse,
        itemBuilder: (context, index) {
          final tileIndex = index % widget.tiles.length;
          final tile = widget.tiles[tileIndex];
          return Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: _ShowcaseCard(
              key: ValueKey('${widget.columnIndex}-$index'),
              tile: tile,
              delayMs: widget.columnIndex * 180 + tileIndex * 450,
              periodMs: 2500 + (tileIndex % 3) * 450,
            ),
          );
        },
      ),
    );
  }
}

class _ShowcaseCard extends StatefulWidget {
  const _ShowcaseCard({
    super.key,
    required this.tile,
    required this.delayMs,
    required this.periodMs,
  });

  final _ShowcaseTile tile;
  final int delayMs;
  final int periodMs;

  @override
  State<_ShowcaseCard> createState() => _ShowcaseCardState();
}

class _ShowcaseCardState extends State<_ShowcaseCard> {
  static const _morphPastels = [
    Color(0xFFEFE9FA),
    Color(0xFFE6F1FC),
    Color(0xFFFDF2D8),
    Color(0xFFE5F6EE),
  ];

  int _variant = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: widget.delayMs), _startLoop);
  }

  void _startLoop() {
    if (!mounted) return;
    _advance();
    _timer?.cancel();
    _timer = Timer.periodic(
      Duration(milliseconds: widget.periodMs),
      (_) => _advance(),
    );
  }

  void _advance() {
    if (!mounted) return;
    setState(() => _variant++);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Color get _color {
    if (_variant == 0) return widget.tile.color;
    return _morphPastels[(_variant - 1) % _morphPastels.length];
  }

  double get _height => _variant.isEven ? 110 : 145;
  double get _iconSize => widget.tile.iconSize;

  Widget _singleIcon(IconData icon) {
    return SizedBox.square(
      dimension: _iconSize,
      child: Icon(icon, size: _iconSize, color: widget.tile.iconColor),
    );
  }

  Widget _compoundIcon(IconData? secondaryIcon) {
    return SizedBox.square(
      dimension: _iconSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 0,
            bottom: 4,
            child: Icon(
              widget.tile.icon,
              size: _iconSize * 0.68,
              color: widget.tile.iconColor,
            ),
          ),
          Positioned(
            right: 0,
            top: 4,
            child: Icon(
              secondaryIcon,
              size: _iconSize * 0.55,
              color: widget.tile.iconColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    final secondaryIcon = widget.tile.secondaryIcon;
    if (secondaryIcon == null) {
      final icons = [widget.tile.icon, Icons.auto_awesome_rounded];
      return _singleIcon(icons[_variant % icons.length]);
    }

    return switch (_variant % 4) {
      0 => _compoundIcon(secondaryIcon),
      1 => _singleIcon(widget.tile.icon),
      2 => _singleIcon(secondaryIcon),
      _ => _singleIcon(widget.tile.icon),
    };
  }

  Widget _morphSwap(Widget child, Animation<double> animation) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.85, end: 1).animate(curved),
        child: AnimatedBuilder(
          animation: curved,
          builder: (context, child) => Transform.rotate(
            angle: (-4 + 8 * curved.value) * 3.141592653589793 / 180,
            child: child,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion && _timer != null) {
      _timer?.cancel();
      _timer = null;
    }

    return AnimatedContainer(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
      width: 108,
      height: _height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: _FlowingIcon(
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 550),
            switchInCurve: Curves.easeInOutCubic,
            switchOutCurve: Curves.easeInOutCubic,
            transitionBuilder: reduceMotion
                ? AnimatedSwitcher.defaultTransitionBuilder
                : _morphSwap,
            child: KeyedSubtree(
              key: ValueKey('icon-$_variant'),
              child: _content(),
            ),
          ),
        ),
      ),
    );
  }
}

class _FlowingIcon extends StatefulWidget {
  const _FlowingIcon({required this.child});

  final Widget child;

  @override
  State<_FlowingIcon> createState() => _FlowingIconState();
}

class _FlowingIconState extends State<_FlowingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (_reduceMotion) return child!;
        final amount = Curves.easeInOut.transform(_controller.value);
        return Transform.translate(
          offset: Offset(0, -2.5 * amount),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _ShopifyHeroBackground extends StatefulWidget {
  const _ShopifyHeroBackground();

  @override
  State<_ShopifyHeroBackground> createState() => _ShopifyHeroBackgroundState();
}

class _ShopifyHeroBackgroundState extends State<_ShopifyHeroBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => SizedBox.expand(
        child: CustomPaint(
          painter: _ShopifyHeroPainter(progress: _controller.value),
        ),
      ),
    );
  }
}

class _ShopifyHeroPainter extends CustomPainter {
  const _ShopifyHeroPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // No opaque fill: the grid is the hero's backdrop now, so this layer only
    // contributes the ambient blobs on top of the page colour.
    final travel = Curves.easeInOut.transform(progress);
    final blurPaint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
    final shortest = size.shortestSide;

    void blob(Offset center, Color color, double radius) {
      canvas.drawCircle(
        center,
        shortest * radius,
        blurPaint..color = color.withValues(alpha: 0.48),
      );
    }

    blob(
      Offset(size.width * (0.24 + 0.12 * travel), size.height * 0.28),
      const Color(0xFFF6F3FF),
      0.46,
    );
    blob(
      Offset(size.width * (0.78 - 0.10 * travel), size.height * 0.18),
      const Color(0xFFF9EEF2),
      0.38,
    );
    blob(
      Offset(size.width * (0.66 + 0.10 * (1 - travel)), size.height * 0.68),
      const Color(0xFFE6F1FC),
      0.42,
    );
    blob(
      Offset(size.width * (0.18 + 0.10 * travel), size.height * 0.78),
      const Color(0xFFE5F6EE),
      0.34,
    );
  }

  @override
  bool shouldRepaint(covariant _ShopifyHeroPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Standalone preview: `flutter run -t lib/features/auth/presentation/screens/sign_in_screen.dart`
void main() {
  runApp(const MaterialApp(home: SignInScreen()));
}
