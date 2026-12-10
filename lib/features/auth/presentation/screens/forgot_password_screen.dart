import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/features/auth/domain/usecases/forgot_password.dart';
import 'package:posfrontend/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:posfrontend/features/auth/presentation/viewmodels/forgot_password_view_model.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';
import 'package:posfrontend/shared/widgets/recovery_illustrations.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// Password recovery in two beats: identify the account, then prove it.
///
/// The screen used to show both controls at once — an email field with a Send
/// OTP button, and (after sending) an OTP field appearing underneath, leaving
/// a disabled email box and two competing buttons on one page. That reads as a
/// form that grew a second head rather than as a process.
///
/// It is now two real steps driven by the view model's [otpSent]:
///
///  1. Ask for the address, with one call to action.
///  2. Replace the address field with a confirmation panel (and a way back to
///     edit it), then take the six-digit code in individual boxes.
///
/// The view model is untouched: [ForgotPasswordViewModel] still owns the calls,
/// the field errors and the reset token, so nothing about the API sequence
/// changed — only the presentation.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _otpFocus = FocusNode();

  late final ForgotPasswordViewModel _viewModel;

  /// Seconds left before the code can be requested again. Zero means the resend
  /// link is live. A countdown is not decoration: without one, people hammer
  /// resend, and every extra request invalidates the previous code.
  Timer? _resendTimer;
  int _resendIn = 0;

  /// True when the user has asked to edit the address after a code went out.
  /// The view model keeps `otpSent`, so the step is derived from both flags
  /// rather than by resetting state that also holds the pending code.
  bool _editingEmail = false;

  bool get _showCode => _viewModel.otpSent && !_editingEmail;

  @override
  void initState() {
    super.initState();
    _viewModel = ForgotPasswordViewModel(
      sendOtpUseCase: getIt<SendForgotPasswordOtpUseCase>(),
      verifyOtpUseCase: getIt<VerifyForgotPasswordOtpUseCase>(),
      resetPasswordUseCase: getIt<ResetPasswordUseCase>(),
    );
    _emailController.addListener(
      () => _viewModel.setEmail(_emailController.text),
    );
    _otpController.addListener(() => _viewModel.setOtp(_otpController.text));
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _viewModel.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email is required';
    final valid = RegExp(
      r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
    ).hasMatch(email);
    return valid ? null : 'Enter a valid email';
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

  Future<void> _handleSendOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final success = await _viewModel.sendOtp();
    if (!mounted) return;
    if (success) {
      setState(() => _editingEmail = false);
      _startResendCountdown();
      _otpController.clear();
      showSuccessSnackBar(context, 'OTP sent to your email');
      // The code is the next thing to type: focus it as soon as it exists.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocus.requestFocus();
      });
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final success = await _viewModel.verifyOtp();
    if (!success || !mounted) return;
    Navigator.pushReplacement(
      context,
      AppPageTransitions.authSmooth<void>(
        ResetPasswordScreen(
          email: _viewModel.email,
          resetToken: _viewModel.resetToken,
        ),
      ),
    );
  }

  void _editEmail() {
    _resendTimer?.cancel();
    setState(() {
      _editingEmail = true;
      _resendIn = 0;
    });
    _otpController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final loading = _viewModel.isLoading;

        return AuthFlowScaffold(
          maxWidth: 430,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Centerpiece illustration — one flat vector per step, centered,
              // with generous vertical space. The art changes with the step;
              // the rest of the header stays put.
              Center(
                child: SizedBox(
                  width: 240,
                  height: _showCode ? 120 : 180,
                  child: _showCode
                      ? const OtpIllustration()
                      : const ForgotPasswordIllustration(),
                ),
              ),
              const SizedBox(height: 32),
              AuthHeading(
                title: _showCode
                    ? context.l10n.t('Check your inbox')
                    : context.l10n.t('Forgot Password?'),
                script: _showCode
                    ? context.l10n.t('Almost back in.')
                    : context.l10n.t('No worries — we will get you back in.'),
                subtitle: _showCode
                    ? context.l10n.t(
                        'Enter the 6-digit code from the email to continue.',
                      )
                    : context.l10n.t(
                        ''
                        ,
                      ),
              ),
              const SizedBox(height: 28),
              Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _showCode
                      ? _buildCodeStep(loading: loading)
                      : _buildEmailStep(loading: loading),
                ),
              ),
              if (_viewModel.errorMessage != null) ...[
                const SizedBox(height: 16),
                AuthErrorBanner(message: _viewModel.errorMessage!),
              ],
              const SizedBox(height: 26),
              AuthInlineLink(
                prompt: context.l10n.t('Remember your password?'),
                action: context.l10n.t('Back to Login'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildEmailStep({required bool loading}) {
    return [
      TextFormField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        autofocus: true,
        validator: _validateEmail,
        onFieldSubmitted: (_) => _handleSendOtp(),
        decoration: authFieldDecoration(
          context,
          icon: Icons.mail_outline_rounded,
          hint: context.l10n.t('Enter your email'),
          pill: true,
        ),
      ),
      const SizedBox(height: 20),
      AuthPrimaryButton(
        label: context.l10n.t('Send OTP'),
        loading: loading,
        onPressed: _handleSendOtp,
      ),
      const SizedBox(height: 18),
      const _PrivacyNote(),
    ];
  }

  List<Widget> _buildCodeStep({required bool loading}) {
    return [
      AuthNotice(
        icon: Icons.mark_email_unread_outlined,
        title: context.l10n.t('Code sent'),
        message: _viewModel.email,
        actionLabel: context.l10n.t('Change'),
        onAction: loading ? null : _editEmail,
      ),
      const SizedBox(height: 22),
      _OtpBoxes(
        controller: _otpController,
        focusNode: _otpFocus,
        enabled: !loading,
        onSubmitted: _handleVerifyOtp,
      ),
      if (_viewModel.fieldErrors['otp'] != null) ...[
        const SizedBox(height: 8),
        Text(
          _viewModel.fieldErrors['otp']!,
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
                onPressed: loading ? null : _handleSendOtp,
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
        onPressed: _handleVerifyOtp,
      ),
      const SizedBox(height: 18),
      const _PrivacyNote(),
    ];
  }
}

/// Six boxes drawn over one real field.
///
/// One [TextField] underneath the boxes rather than six controllers: it keeps
/// paste, autofill from a mail app's "copy code" and the platform's delete
/// behaviour working, all of which break the moment the code is split into six
/// inputs with manual focus juggling. The field itself is transparent, so the
/// boxes are the only thing visible.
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

/// One line of reassurance under the form. Recovery screens ask for an address
/// people are often unsure about; saying what happens to it costs a line and
/// removes a hesitation.
class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.shield_outlined, size: 14, color: tone.muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            context.l10n.t('Only used to verify it is really you.'),
            style: TextStyle(
              color: tone.muted,
              fontSize: AppTypography.labelSmallSize,
            ),
          ),
        ),
      ],
    );
  }
}
