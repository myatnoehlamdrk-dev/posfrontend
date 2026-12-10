import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/features/auth/domain/usecases/forgot_password.dart';
import 'package:posfrontend/features/auth/presentation/viewmodels/forgot_password_view_model.dart';
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_input_decoration.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/gradient_button.dart';
import 'package:posfrontend/shared/widgets/recovery_illustrations.dart';
import 'package:posfrontend/shared/widgets/required_label.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String email;
  final String resetToken;

  const ResetPasswordScreen({
    super.key,
    required this.email,
    required this.resetToken,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final ForgotPasswordViewModel _viewModel;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _viewModel = ForgotPasswordViewModel(
      sendOtpUseCase: getIt<SendForgotPasswordOtpUseCase>(),
      verifyOtpUseCase: getIt<VerifyForgotPasswordOtpUseCase>(),
      resetPasswordUseCase: getIt<ResetPasswordUseCase>(),
    );
    _viewModel.setEmail(widget.email);
    _viewModel.setResetToken(widget.resetToken);
    _passwordController.addListener(
      () => _viewModel.setNewPassword(_passwordController.text),
    );
    _confirmPasswordController.addListener(
      () => _viewModel.setConfirmPassword(_confirmPasswordController.text),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleResetPassword() async {
    final success = await _viewModel.resetPassword();
    if (success && mounted) {
      showSuccessSnackBar(context, 'Password reset successful!');
      Navigator.pushAndRemoveUntil(
        context,
        AppPageTransitions.fade<void>(const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final errors = _viewModel.fieldErrors;
        final loading = _viewModel.isLoading;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildHeaderIcon(),
                    const SizedBox(height: 20),
                    Text(
                      context.l10n.t('Reset Password'),
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: AppTypography.displaySmallSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n
                          .t('Create a new password for {v1}')
                          .replaceAll('{v1}', (widget.email).toString()),
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: AppTypography.bodySmallSize,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 36),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RequiredLabel('New Password'),
                    ),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: appInputDecoration(
                        context,
                        icon: Icons.lock_outline,
                        hint: context.l10n.t('Enter new password'),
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
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: p.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RequiredLabel('Confirm Password'),
                    ),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleResetPassword(),
                      decoration: appInputDecoration(
                        context,
                        icon: Icons.lock_outline,
                        hint: context.l10n.t('Confirm new password'),
                        errorText: errors['password_confirmation'],
                        suffixIcon: IconButton(
                          tooltip: 'Toggle password visibility',
                          onPressed: () {
                            setState(() {
                              _obscureConfirm = !_obscureConfirm;
                            });
                          },
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: p.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    GradientButton(
                      label: context.l10n.t('Reset Password'),
                      loading: loading,
                      onPressed: _handleResetPassword,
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
                    const SizedBox(height: 24),
                    _buildBackToLogin(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderIcon() {
    // Centerpiece illustration, replacing the photographic badge: a
    // horizontal padlock, accent left block + white keyhole right block.
    return const SizedBox(
      width: 240,
      height: 120,
      child: LockIllustration(),
    );
  }

  Widget _buildBackToLogin() {
    final p = context.palette;
    // Wrap rather than Row: translated prompts run long (Myanmar is ~400dp at
    // 14px), and both halves need to be able to move onto a second line instead
    // of throwing a RenderFlex overflow.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        Text(
          context.l10n.t('Remember your password?'),
          style: TextStyle(
            color: p.textMuted,
            fontSize: AppTypography.bodySmallSize,
          ),
        ),
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Text(
            context.l10n.t('Back to Login'),
            style: TextStyle(
              color: AppColors.primary,
              fontSize: AppTypography.bodySmallSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
