import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// Design tokens for the signed-out flow: sign-in, password recovery and shop
/// setup.
///
/// The sign-in screen was rebuilt around a light, borderless look — white page,
/// soft grey fields, one violet gradient call to action, headings in Nunito and
/// accents in Dancing Script. The recovery and shop screens sit one tap away
/// from it, so they have to speak the same language: a user should not feel the
/// product change under them between "Sign in" and "Forgot password?".
///
/// Light is pinned to the exact values the sign-in screen uses, so the two
/// screens really are the same white. Dark is derived from [AppPalette] rather
/// than pinned, because those same whites would be unreadable on a dark till and
/// the rest of the app already switches with the theme.
@immutable
class AuthFlowTone {
  const AuthFlowTone({
    required this.page,
    required this.ink,
    required this.muted,
    required this.fill,
    required this.border,
    required this.focus,
    required this.primary,
    required this.buttonTop,
    required this.buttonBottom,
    required this.tint,
    required this.divider,
    required this.dangerBg,
    required this.dangerBorder,
    required this.dangerFg,
    required this.isDark,
  });

  final Color page;
  final Color ink;
  final Color muted;
  final Color fill;
  final Color border;
  final Color focus;
  final Color primary;
  final Color buttonTop;
  final Color buttonBottom;
  final Color tint;
  final Color divider;
  final Color dangerBg;
  final Color dangerBorder;
  final Color dangerFg;
  final bool isDark;

  static const AuthFlowTone _light = AuthFlowTone(
    page: Colors.white,
    ink: Color(0xFF14142B),
    muted: Color(0xFF6E7191),
    fill: Color(0xFFF5F6FA),
    border: Color(0xFFD9DBE9),
    focus: Color(0xFF7B4CE2),
    primary: Color(0xFF7B4CE2),
    buttonTop: Color(0xFF8658EA),
    buttonBottom: Color(0xFF7342DF),
    tint: Color(0xFFF4F0FF),
    divider: Color(0xFFE4E6EF),
    dangerBg: Color(0xFFFDECEF),
    dangerBorder: Color(0xFFF4C4CB),
    dangerFg: Color(0xFFB42318),
    isDark: false,
  );

  static AuthFlowTone of(BuildContext context) {
    if (!context.isDark) return _light;
    final p = context.palette;
    return AuthFlowTone(
      page: p.scaffoldBg,
      ink: p.textPrimary,
      muted: p.textMuted,
      fill: p.surfaceAlt,
      border: p.border,
      focus: p.accentText,
      primary: p.primary,
      buttonTop: p.primary,
      buttonBottom: p.primaryDark,
      tint: p.selectionTint,
      divider: p.border,
      dangerBg: p.dangerBg,
      dangerBorder: p.dangerFg.withValues(alpha: 0.35),
      dangerFg: p.dangerFg,
      isDark: true,
    );
  }

  /// Page title. Nunito's round terminals carry the size at 800 without the
  /// slightly starched look Poppins gets at display weights.
  static const TextStyle headline = TextStyle(
    fontFamily: 'Nunito',
    fontSize: 27,
    fontWeight: FontWeight.w800,
    height: 1.14,
    letterSpacing: -0.4,
    fontFamilyFallback: ['NotoSansMyanmar', 'NotoSansThai'],
  );

  /// The handwritten accent under the title, matching the sign-in tagline.
  /// Script faces have a small x-height, so it runs larger than body text to
  /// keep the same optical size.
  static const TextStyle script = TextStyle(
    fontFamily: 'DancingScript',
    fontSize: 21,
    fontWeight: FontWeight.w700,
    height: 1.2,
    fontFamilyFallback: ['NotoSansMyanmar', 'NotoSansThai'],
  );
}

/// Chrome shared by every screen in the signed-out flow.
///
/// A back affordance in the top-left, a scrollable column centred horizontally,
/// and a width cap — the same three things the sign-in screen does, minus the
/// hero. Keeping the scroll *inside* the scaffold means a form that grows (an
/// OTP field appearing, a validation banner) never pushes the keyboard off the
/// focused input on a short phone.
class AuthFlowScaffold extends StatelessWidget {
  const AuthFlowScaffold({
    super.key,
    required this.child,
    this.onBack,
    this.maxWidth = 440,
    this.padding = const EdgeInsets.fromLTRB(24, 4, 24, 32),
    this.trailing,
    this.onRefresh,
  });

  final Widget child;

  /// Defaults to popping the route. Pass [hideBack] instead when the screen has
  /// nothing behind it, so an empty 44pt target is not left in the corner.
  final VoidCallback? onBack;

  final double maxWidth;
  final EdgeInsets padding;

  /// Small accessory in the top-right — a step counter, usually.
  final Widget? trailing;

  /// Wraps the scroll view in a [RefreshIndicator]. Kept on the scaffold
  /// because the scrollable has to be a *descendant* of the indicator for the
  /// drag gesture to work; wrapping the scaffold from outside would leave the
  /// indicator listening to a list it cannot see.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: tone.page,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 0),
              child: Row(
                children: [
                  if (canPop)
                    CircleBackButton(onTap: onBack)
                  else
                    const SizedBox(width: 44),
                  const Spacer(),
                  ?trailing,
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scroll = SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: padding,
                    child: ConstrainedBox(
                      // Floor at the viewport height so a short form sits in the
                      // middle instead of hugging the top edge, while a tall one
                      // still starts at the top and scrolls.
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - padding.vertical)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: child,
                        ),
                      ),
                    ),
                  );
                  final refresh = onRefresh;
                  return refresh == null
                      ? scroll
                      : RefreshIndicator(
                          color: tone.primary,
                          onRefresh: refresh,
                          child: scroll,
                        );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular back button used across the login/recovery screens.
class CircleBackButton extends StatelessWidget {
  const CircleBackButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onTap ?? () => Navigator.maybePop(context),
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        maximumSize: const Size(44, 44),
        backgroundColor: tone.fill,
        foregroundColor: tone.ink,
        shape: const CircleBorder(),
      ),
      icon: const Icon(Icons.arrow_back_rounded, size: 20),
    );
  }
}

/// The rounded violet tile that opens each screen, replacing the photographic
/// avatar badges the recovery screen used to carry.
class AuthBadge extends StatelessWidget {
  const AuthBadge({super.key, required this.icon, this.size = 54});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tone.buttonTop, tone.buttonBottom],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: tone.primary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.46),
    );
  }
}

/// Title block: badge, headline, optional script accent, optional supporting
/// line. Centred because every screen in this flow is a single narrow column.
class AuthHeading extends StatelessWidget {
  const AuthHeading({
    super.key,
    required this.title,
    this.badge,
    this.script,
    this.subtitle,
  });

  final String title;
  final IconData? badge;
  final String? script;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (badge != null) ...[
          AuthBadge(icon: badge!),
          const SizedBox(height: 20),
        ],
        Text(
          title,
          textAlign: TextAlign.center,
          style: AuthFlowTone.headline.copyWith(color: tone.ink),
        ),
        if (script != null) ...[
          const SizedBox(height: 6),
          Text(
            script!,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: AuthFlowTone.script.copyWith(color: tone.primary),
          ),
        ],
        if (subtitle != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tone.muted,
                fontSize: AppTypography.bodySmallSize,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Field decoration for the flow: filled, low-contrast until focused, 54pt tall
/// once the dense padding is applied — the same metrics as the sign-in fields.
InputDecoration authFieldDecoration(
  BuildContext context, {
  required String hint,
  IconData? icon,
  String? errorText,
  Widget? suffixIcon,
  bool enabled = true,
  bool pill = false,
}) {
  final tone = AuthFlowTone.of(context);
  // `pill` rounds a field to match pill buttons; on multi-line boxes the curve
  // degrades to rounded-rectangle, never past half the current height.
  final radius = BorderRadius.all(Radius.circular(pill ? 27 : 14));

  OutlineInputBorder side(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: tone.muted,
      fontSize: AppTypography.labelMediumSize,
    ),
    errorText: errorText,
    errorStyle: TextStyle(
      fontSize: AppTypography.labelSmallSize,
      color: tone.dangerFg,
    ),
    errorMaxLines: 2,
    // A prefix icon is centred against the whole field, which on a multi-line
    // input puts it halfway down the box, away from the first line of text.
    // Call sites with `maxLines > 1` pass no icon.
    prefixIcon: icon == null ? null : Icon(icon, color: tone.muted, size: 20),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: enabled ? tone.fill : tone.fill.withValues(alpha: 0.6),
    isDense: true,
    contentPadding: EdgeInsets.symmetric(
      horizontal: pill ? 18 : 14,
      vertical: 16,
    ),
    border: side(tone.border),
    enabledBorder: side(tone.border),
    disabledBorder: side(tone.border),
    focusedBorder: side(tone.focus, 1.5),
    errorBorder: side(tone.dangerFg),
    focusedErrorBorder: side(tone.dangerFg, 1.5),
  );
}

/// The single primary action. Gradient rather than flat, because it is the one
/// saturated object on the page and the sign-in button already reads that way.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.trailingIcon = Icons.arrow_forward_rounded,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    final enabled = onPressed != null && !loading;

    return SizedBox(
      height: 54,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled
              ? LinearGradient(
                  colors: [tone.buttonTop, tone.buttonBottom],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          color: enabled ? null : tone.fill,
          borderRadius: BorderRadius.circular(999),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: tone.primary.withValues(alpha: 0.26),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: tone.muted,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: enabled ? Colors.white : tone.muted,
                              fontSize: AppTypography.bodyMediumSize,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                        if (trailingIcon != null) ...[
                          const SizedBox(width: 8),
                          Icon(
                            trailingIcon,
                            size: 19,
                            color: enabled ? Colors.white : tone.muted,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Failure banner. One shape for every failure in the flow, so a rejected OTP
/// and a rejected email do not look like two different products.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tone.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.dangerBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: tone.dangerFg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: tone.dangerFg,
                fontSize: AppTypography.labelMediumSize,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tinted information panel: "code sent to …", "choose the shop you belong to".
/// Carries an optional inline action ("Change", "Clear").
class AuthNotice extends StatelessWidget {
  const AuthNotice({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tone.ink,
                    fontSize: AppTypography.labelMediumSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: TextStyle(
                      color: tone.muted,
                      fontSize: AppTypography.labelSmallSize,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: tone.primary,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: AppTypography.labelMediumSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// "Step 1 of 2" with a two-segment rail underneath.
///
/// Replaces the numbered circles the wizard used to show: on a phone the circles
/// took more width than they were worth and the labels were dropped below 460pt,
/// leaving two anonymous numbers. A rail reads as progress at a glance and the
/// counter states it in words.
class AuthStepBar extends StatelessWidget {
  const AuthStepBar({
    super.key,
    required this.current,
    required this.total,
    required this.label,
  });

  /// 1-based, so the copy can read "Step 1 of 2" without an off-by-one at the
  /// call site.
  final int current;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tone.ink,
                  fontSize: AppTypography.labelMediumSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              'Step $current of $total',
              style: TextStyle(
                color: tone.muted,
                fontSize: AppTypography.labelSmallSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: i < current
                        ? LinearGradient(
                            colors: [tone.buttonTop, tone.buttonBottom],
                          )
                        : null,
                    color: i < current ? null : tone.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (i < total - 1) const SizedBox(width: 6),
            ],
          ],
        ),
      ],
    );
  }
}

/// Muted sentence with a violet inline action, used for "Back to sign in" and
/// similar escapes. A [Wrap] rather than a row so a long translation wraps
/// instead of overflowing.
class AuthInlineLink extends StatelessWidget {
  const AuthInlineLink({
    super.key,
    required this.prompt,
    required this.action,
    required this.onTap,
  });

  final String prompt;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        Text(
          prompt,
          style: TextStyle(
            color: tone.muted,
            fontSize: AppTypography.bodySmallSize,
          ),
        ),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              action,
              style: TextStyle(
                color: tone.primary,
                fontSize: AppTypography.bodySmallSize,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
