import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/features/auth/domain/usecases/verify_account.dart';
import 'package:posfrontend/features/auth/presentation/viewmodels/verify_account_view_model.dart';
import 'package:posfrontend/features/auth/presentation/screens/account_verified_transition.dart';
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';
import 'package:posfrontend/shared/widgets/recovery_illustrations.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// Layout thresholds, matching the other auth screens so a window flips to the
/// desktop treatment in the same place everywhere.
///
/// This screen has no brand pane to split with — it is one short form — so
/// "desktop" means the form is lifted onto a capped card instead of stretching
/// across the window. The extra pane the other auth screens use would be
/// decoration here, not information.
class _VerifyLayout {
  _VerifyLayout._();

  static const double cardFrom = 600;
  static const double formMaxWidth = 440;
  static const double cardMaxWidth = 460;
  static const double cardPadding = 32;
}

class VerifyAccountScreen extends StatefulWidget {
  final String email;

  /// Whether to request a code as the screen opens.
  ///
  /// The register flow already mails a code the moment the account is
  /// created, so auto-resending here put two "Verify your email address"
  /// mails in the inbox for every sign-up. The login flow -- an unverified
  /// account trying to sign in -- has no fresh code in the air, so it keeps
  /// the auto-send.
  final bool sendOnOpen;

  /// True when the account linked to an existing shop and is still waiting for
  /// that shop to approve it. Verifying the email does not activate the
  /// membership, so the success message must not promise a sign-in that the
  /// login endpoint will refuse.
  final bool pendingApproval;

  /// Whether this verification belongs to the registration flow. When true,
  /// verified email hands off to a short account-created transition before
  /// login.
  final bool fromRegister;

  /// The registered person's name used in the account-created transition.
  final String name;

  const VerifyAccountScreen({
    super.key,
    required this.email,
    this.sendOnOpen = true,
    this.pendingApproval = false,
    this.fromRegister = false,
    this.name = '',
  });

  @override
  State<VerifyAccountScreen> createState() => _VerifyAccountScreenState();
}

class _VerifyAccountScreenState extends State<VerifyAccountScreen> {
  final _otpController = TextEditingController();
  final _otpFocus = FocusNode();

  late final VerifyAccountViewModel _viewModel;

  /// Seconds before another verification code can be requested.
  Timer? _resendTimer;
  int _resendIn = 0;

  /// Shown after register verification, before returning to login.
  bool _showRegisteredTransition = false;

  @override
  void initState() {
    super.initState();
    _viewModel = VerifyAccountViewModel(
      sendOtpUseCase: getIt<SendOtpUseCase>(),
      verifyOtpUseCase: getIt<VerifyOtpUseCase>(),
    );
    _viewModel.setEmail(widget.email);
    _otpController.addListener(() => _viewModel.setOtp(_otpController.text));

    if (widget.sendOnOpen) {
      _viewModel.sendOtp();
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _viewModel.dispose();
    _otpController.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final success = await _viewModel.verifyOtp();
    if (success && mounted) {
      FocusScope.of(context).unfocus();
      if (widget.fromRegister) {
        setState(() => _showRegisteredTransition = true);
        return;
      }
      // A linked account is only pending: the email is confirmed, but the shop
      // still has to approve it before login issues a session. Saying "you can
      // now login" here would send the user straight into a rejection.
      showSuccessSnackBar(
        context,
        widget.pendingApproval
            ? 'Email verified. Waiting for the shop owner to approve your request.'
            : 'Email verified! You can now login.',
      );
      _goToLogin();
    }
  }

  void _goToLogin() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      AppPageTransitions.fade<void>(const LoginScreen()),
      (route) => false,
    );
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _resendIn -= 1);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  Future<void> _handleResendOtp() async {
    final success = await _viewModel.sendOtp();
    if (success && mounted) {
      _startResendCountdown();
      showSuccessSnackBar(context, 'OTP sent to your email');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_showRegisteredTransition) {
          return AccountVerifiedTransition(
            onFinished: _goToLogin,
            pendingApproval: widget.pendingApproval,
            name: widget.name,
          );
        }
        final errors = _viewModel.fieldErrors;
        final loading = _viewModel.isLoading;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final carded = constraints.maxWidth >= _VerifyLayout.cardFrom;
                return _centeredScroll(
                  maxWidth: carded
                      ? _VerifyLayout.cardMaxWidth
                      : _VerifyLayout.formMaxWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildHeaderIcon(),
                      const SizedBox(height: 20),
                      _buildHeading(),
                      const SizedBox(height: 28),
                      if (carded)
                        _card(
                          child: _buildForm(errors: errors, loading: loading),
                        )
                      else
                        _buildForm(errors: errors, loading: loading),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeading() {
    final p = context.palette;
    return Column(
      children: [
        Text(
          context.l10n.t('Check your inbox'),
          style: TextStyle(
            color: p.textPrimary,
            fontSize: AppTypography.displaySmallSize,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          context.l10n.t(''),
          style: TextStyle(
            color: AppColors.primary,
            fontSize: AppTypography.bodySmallSize,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            context.l10n.t(
              'Enter the 6-digit code from the email to continue.',
            ),
            style: TextStyle(
              color: p.textMuted,
              fontSize: AppTypography.bodySmallSize,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _buildForm({
    required Map<String, String?> errors,
    required bool loading,
  }) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AuthNotice(
          icon: Icons.mark_email_unread_outlined,
          title: context.l10n.t('Code sent'),
          message: widget.email,
        ),
        const SizedBox(height: 22),
        _OtpBoxes(
          controller: _otpController,
          focusNode: _otpFocus,
          enabled: !loading,
          onSubmitted: _handleVerify,
        ),
        if (errors['otp'] != null) ...[
          const SizedBox(height: 8),
          Text(
            errors['otp']!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AuthFlowTone.of(context).dangerFg,
              fontSize: AppTypography.labelSmallSize,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.center,
          child: _resendIn > 0
              ? Text(
                  '${context.l10n.t('Resend OTP')} · ${_resendIn}s',
                  style: TextStyle(
                    color: AuthFlowTone.of(context).muted,
                    fontSize: AppTypography.labelMediumSize,
                  ),
                )
              : TextButton(
                  onPressed: loading ? null : _handleResendOtp,
                  style: TextButton.styleFrom(
                    foregroundColor: AuthFlowTone.of(context).primary,
                    textStyle: const TextStyle(
                      fontSize: AppTypography.labelMediumSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(context.l10n.t('Resend OTP')),
                ),
        ),
        const SizedBox(height: 8),
        AuthPrimaryButton(
          label: context.l10n.t('Verify OTP'),
          loading: loading,
          onPressed: _handleVerify,
        ),
        if (_viewModel.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _viewModel.errorMessage!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: AppTypography.labelMediumSize,
              ),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shield_outlined, size: 14, color: p.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.l10n.t('Only used to verify it is really you.'),
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: AppTypography.labelSmallSize,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        // Wrap rather than Row: translated prompts run long and would overflow
        // on a phone instead of wrapping.
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 2,
          children: [
            Text(
              context.l10n.t('Already verified?'),
              style: TextStyle(
                color: p.textMuted,
                fontSize: AppTypography.bodySmallSize,
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.pushReplacement(
                context,
                AppPageTransitions.authSmooth<void>(const LoginScreen()),
              ),
              child: Text(
                context.l10n.t('Back to Login'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: AppTypography.bodySmallSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Scrolls when the content is taller than the window, centres when it is
  /// not. The `minHeight` floor is what makes those two agree.
  Widget _centeredScroll({
    required Widget child,
    required double maxWidth,
    required EdgeInsets padding,
  }) {
    return LayoutBuilder(
      builder: (ctx, c) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: c.maxHeight - padding.vertical,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  /// The desktop surface: same fill, radius, border and shadow as the login and
  /// reset cards, so the form looks like the same object on every auth page.
  Widget _card({required Widget child}) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(_VerifyLayout.cardPadding),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.cardShadow,
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeaderIcon() {
    return const SizedBox(
      width: 240,
      height: 120,
      child: CheckInboxIllustration(),
    );
  }
}

/// Six boxes drawn over one real field, matching password recovery.
///
/// One [TextField] underneath the boxes rather than six controllers: it keeps
/// paste, autofill from a mail app's "copy code" and platform delete behaviour
/// working. The field itself is transparent, so the boxes are the only thing
/// visible.
class _OtpBoxes extends StatelessWidget {
  const _OtpBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onSubmitted;

  static const _length = 6;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final code = value.text;
        return AnimatedBuilder(
          animation: focusNode,
          builder: (context, _) {
            final focused = focusNode.hasFocus;
            // The caret sits in the first empty box; once full it stays on the
            // last one so the state still reads as "editing".
            final cursor = code.length.clamp(0, _length - 1);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => focusNode.requestFocus(),
              child: SizedBox(
                height: 60,
                child: Stack(
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < _length; i++) ...[
                          Expanded(child: _box(tone, code, i, focused, cursor)),
                          if (i < _length - 1) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    Positioned.fill(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        enabled: enabled,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        onSubmitted: (_) => onSubmitted(),
                        maxLength: _length,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        showCursor: false,
                        style: const TextStyle(
                          color: Colors.transparent,
                          fontSize: 1,
                          height: 1,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          counterText: '',
                          isCollapsed: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _box(
    AuthFlowTone tone,
    String code,
    int index,
    bool focused,
    int cursor,
  ) {
    final filled = index < code.length;
    final active = focused && index == cursor;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active || (filled && !focused) ? tone.focus : tone.border,
          width: active ? 1.8 : 1.2,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: tone.primary.withValues(alpha: 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Text(
        filled ? code[index] : '',
        style: TextStyle(
          color: tone.ink,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
