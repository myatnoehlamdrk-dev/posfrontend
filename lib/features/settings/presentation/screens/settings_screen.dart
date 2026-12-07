// No `hide ThemeMode` any more: the feature's own enum is `AppThemeMode`, so
// there was never a collision to dodge, and hiding it only hid Flutter's.
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:posfrontend/core/auth/session_cleanup.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/core/utils/image_compressor.dart';
import 'package:posfrontend/features/team/domain/usecases/team_usecases.dart';
import 'package:posfrontend/features/team/presentation/screens/team_screen.dart';
import 'package:posfrontend/shared/l10n/app_strings.dart';
import 'package:posfrontend/shared/l10n/app_language.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/l10n/locale_notifier.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_message.dart';
import 'package:posfrontend/shared/widgets/app_drawer.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/app_shell.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';
import 'package:posfrontend/shared/widgets/refreshable_body.dart';
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:posfrontend/features/settings/domain/entities/feedback.dart';
import 'package:posfrontend/features/settings/domain/entities/settings.dart';
import 'package:posfrontend/features/settings/presentation/screens/privacy_policy_screen.dart';
import 'package:posfrontend/features/settings/presentation/screens/printer_settings_screen.dart';
import 'package:posfrontend/features/settings/presentation/screens/terms_of_service_screen.dart';
import 'package:posfrontend/features/settings/presentation/viewmodels/settings_view_model.dart';
import 'package:posfrontend/features/settings/presentation/widgets/settings_skeleton.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';
import 'package:posfrontend/shared/widgets/hover_spotlight.dart';
import 'package:posfrontend/shared/widgets/premium_image_upload.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final SettingsViewModel _viewModel;
  bool _isLoggingOut = false;

  /// Number of join requests waiting for a decision. Null until loaded (or
  /// when the signed-in role cannot manage the team), which is why the row can
  /// show a badge only when there is something real to count.
  int? _pendingCount;
  bool _pendingCountRequested = false;

  // Orange and red are mid-tone brand accents that read correctly on both
  // light and dark surfaces, so they stay const. The neutrals have to track
  // brightness and therefore resolve from the active theme.
  static const Color orange = AppColors.orangeBright;
  static const Color red = AppColors.red;

  AppPalette get _p => context.palette;
  Color get titleColor => _p.textPrimary;
  Color get gray => _p.textSecondary;
  Color get border => _p.border;
  Color get sectionGray => _p.textMuted;
  Color get cardBg => _p.chipBg;

  String _userName(BuildContext context) {
    final user = AuthScope.userOf(context);
    final name = user?.fullName.trim() ?? '';
    return name.isNotEmpty ? name : 'Aung Ko Ko';
  }

  String _email(BuildContext context) =>
      AuthScope.userOf(context)?.email ?? 'aungkoko@example.com';

  String _initial(String name) {
    if (name.trim().isEmpty) return 'A';
    return name.trim()[0].toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _viewModel = SettingsViewModel();
    _viewModel.loadSettings();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AuthScope is an InheritedWidget: reading it in initState throws
    // "dependOnInheritedWidgetOfExactType() called before initState completed".
    // The team badge only needs the role once, so guard against the repeated
    // calls didChangeDependencies gets on theme/locale changes.
    if (_pendingCountRequested) return;
    _pendingCountRequested = true;
    if (AuthScope.userOf(context)?.canManageTeam ?? false) {
      _loadPendingCount();
    }
  }

  Future<void> _loadPendingCount() async {
    try {
      final snapshot = await getIt<GetTeamMembersUseCase>()(
        const TeamQueryParams(),
      );
      if (!mounted) return;
      setState(() => _pendingCount = snapshot.pendingCount);
    } catch (_) {
      // A badge is a hint, not a gate; never let it fail the Settings load.
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      active: DrawerDestination.setting,
      scaffoldKey: _scaffoldKey,
      // Page fill sits one step back from the cards, so the cards stay readable
      // in dark where there is no drop shadow to separate them.
      backgroundColor: Colors.transparent,
      wrap: (_, shell) => shell,
      body: (context, isWide) => SafeArea(
        child: Column(
          children: [
            AppScreenTopBar(
              title: context.l10n.t('Setting'),
              // No hamburger on a wide window: the sidebar is already on screen.
              showMenuButton: !isWide,
              onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  return RefreshableBody(
                    onRefresh: () => _viewModel.loadSettings(),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_viewModel.isLoading && !_viewModel.isInitialized)
                            const SettingsSkeleton()
                          else ...[
                            // Four failure paths in this ViewModel —
                            // loadSettings, toggleTheme, setLanguage and the
                            // image upload — call setError()
                            // and then do nothing else with it. The only reader
                            // of errorMessage was the feedback dialog, so a
                            // settings save that silently failed still looked
                            // like it had worked. Reported inline and left up
                            // until the next successful load, because the
                            // local change has already been applied and only
                            // the sync failed — the user needs to know the
                            // device and the server now disagree.
                            if (_viewModel.hasError) ...[
                              AppMessageBanner(
                                message: _viewModel.errorMessage!,
                                kind: AppMessageKind.error,
                                actionLabel: AppStrings.of(context).retry,
                                onAction: () => _viewModel.loadSettings(),
                              ),
                              const SizedBox(height: 16),
                            ],
                            _buildProfileCard(),
                            const SizedBox(height: 28),
                            _sectionHeader('APPEARANCE'),
                            const SizedBox(height: 10),
                            _buildAppearanceCard(),
                            const SizedBox(height: 28),
                            _sectionHeader('REGIONAL'),
                            const SizedBox(height: 10),
                            _buildRegionalCard(),
                            const SizedBox(height: 28),
                            _sectionHeader('SHOP'),
                            const SizedBox(height: 10),
                            _buildShopImageCard(),
                            const SizedBox(height: 12),
                            _buildBusinessCard(),
                            if (AuthScope.userOf(context)?.canManageTeam ??
                                false) ...[
                              const SizedBox(height: 12),
                              _buildTeamCard(),
                            ],
                            const SizedBox(height: 28),
                            _sectionHeader('PRINTER'),
                            const SizedBox(height: 10),
                            _buildPrinterCard(),
                            const SizedBox(height: 28),
                            _sectionHeader('SUPPORT'),
                            const SizedBox(height: 10),
                            _buildSupportCard(),
                            const SizedBox(height: 28),
                            _sectionHeader('ABOUT'),
                            const SizedBox(height: 10),
                            _buildAboutCard(),
                            const SizedBox(height: 32),
                            _buildSignOutButton(),
                            const SizedBox(height: 32),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        context.l10n.t(title),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: sectionGray,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    return HoverSpotlight(
      radius: BorderRadius.circular(16),
      child: GestureDetector(
        onTap: () {},
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: context.palette.cardShadow,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF97316), Color(0xFFD97706)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: orange.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    _initial(_userName(context)),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppTypography.titleSmallSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _userName(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodyLargeSize,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brandPurple.withValues(
                              alpha: 0.15,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.brandPurple.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check,
                                size: 10,
                                color: AppColors.brandPurple,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                _userRole(context),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _email(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelMediumSize,
                        color: gray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right, color: gray, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  /// The signed-in user's role, from the session — not a hardcoded label.
  String _userRole(BuildContext context) {
    final user = AuthScope.userOf(context);
    final role = user?.role.trim() ?? '';
    if (role.isEmpty) return 'Owner';
    return role[0].toUpperCase() + role.substring(1);
  }

  /// One explicit light/dark switch. Following the OS was removed: the server
  /// setting only models light/dark, so an OS-following till drifted out of
  /// sync with it and there was no single source of truth for the theme.
  Widget _buildAppearanceCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return _settingsCard(
      child: _settingsRow(
        icon: isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
        label: isDark ? 'Dark Mode' : 'Light Mode',
        subtitle: isDark
            ? context.l10n.t('Deep obsidian dark theme')
            : context.l10n.t('Crisp daylight theme'),
        tint: AppColors.brandPurple,
        trailing: Switch(
          // No explicit thumb/track colours: the theme's switchTheme already
          // resolves them per brightness, and a hardcoded white thumb is
          // invisible on a light track.
          value: isDark,
          onChanged: (_) => _viewModel.toggleTheme(),
        ),
        onTap: _viewModel.toggleTheme,
      ),
    );
  }

  Widget _buildRegionalCard() {
    return _settingsCard(
      child: _settingsRow(
        icon: Icons.language,
        label: context.l10n.t('Language'),
        subtitle: context.l10n.t('Interface and receipt localization'),
        tint: const Color(0xFF38BDF8),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _viewModel.language,
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                color: gray,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: gray, size: 24),
          ],
        ),
        onTap: _showLanguageSheet,
      ),
    );
  }

  Widget _buildBusinessCard() {
    return _settingsCard(
      child: _settingsRow(
        icon: Icons.business_outlined,
        label: context.l10n.t('Shop Type'),
        subtitle: context.l10n.t(
          'Configure your storefront and inventory mode',
        ),
        tint: AppColors.brandPurple,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _viewModel.shopTypeLabel(_viewModel.shopType),
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                color: gray,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: gray, size: 24),
          ],
        ),
        onTap: _showShopTypeModal,
      ),
    );
  }

  /// Entry point to member approval. Only the owner and managers can decide
  /// who uses the shop, so the row is hidden from everyone else rather than
  /// offering a page that would answer 403.
  Widget _buildTeamCard() {
    final count = _pendingCount ?? 0;
    return _settingsCard(
      child: _settingsRow(
        icon: Icons.manage_accounts_outlined,
        label: context.l10n.t('Team & Access'),
        subtitle: count > 0
            ? '${context.l10n.t('Pending requests')}: $count'
            : context.l10n.t('Approve people joining this shop'),
        tint: const Color(0xFF0EA5E9),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: gray, size: 24),
          ],
        ),
        onTap: () {
          Navigator.of(
            context,
          ).push(AppPageTransitions.fadeSlide<void>(const TeamScreen()));
        },
      ),
    );
  }

  /// Entry point to the printer profiles. The row stays label + chevron like
  /// the support rows — the screen behind it carries the list, and loading
  /// SharedPreferences here just to show a count would add async state to a
  /// card that has never needed any.
  Widget _buildPrinterCard() {
    return _settingsCard(
      child: _settingsRow(
        icon: Icons.print_outlined,
        label: context.l10n.t('Printers'),
        subtitle: context.l10n.t('ESC/POS thermal receipt printers'),
        tint: const Color(0xFF10B981),
        trailing: Icon(Icons.chevron_right, color: gray, size: 24),
        onTap: _openPrinterSettings,
      ),
    );
  }

  void _openPrinterSettings() {
    Navigator.of(
      context,
    ).push(AppPageTransitions.fadeSlide<void>(const PrinterSettingsScreen()));
  }

  Widget _buildShopImageCard() {
    final shopImage = _viewModel.shopImage;
    final hasImage = shopImage.isNotEmpty;

    return _settingsCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.22),
                    ),
                  ),
                  child: const Icon(
                    Icons.image_outlined,
                    color: Color(0xFF818CF8),
                    size: 18,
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
                          fontSize: AppTypography.bodyMediumSize,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.t(
                          'Storefront cover banner shown to visitors',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmallSize,
                          color: gray,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_viewModel.isUploadingImage)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: orange,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            PremiumImageUpload(
              onTap: _viewModel.isUploadingImage ? null : _pickShopImage,
              isBusy: _viewModel.isUploadingImage,
              progress: _viewModel.imageProgress,
              busyLabel: _viewModel.imageUploadPhase,
              imageUrl: hasImage ? shopImage : null,
              height: 150,
              title: context.l10n.t('Upload shop image'),
              subtitle: context.l10n.t('Tap to change shop image'),
              hint: context.l10n.t('JPG or PNG up to 5MB'),
              changeLabel: context.l10n.t('Change photo'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickShopImage() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 85,
    );
    if (xfile == null) return;

    // Before the compression, not after: `compressImage` is main-thread work
    // on a full-size camera photo, and the card used to sit frozen through it.
    _viewModel.beginImageUpload();
    final compressed = await compressImage(xfile);
    if (compressed.oversized && mounted) {
      // Said before the upload rather than after it: the point is the wait
      // the user is now in for.
      showWarningMessage(context, AppStrings.of(context).photoNotOptimized);
    }
    // Awaited, not fire-and-forget: the outcome decides what the user is told
    // afterwards, and an upload nobody waits on is an upload nobody hears
    // about. Failures already surface through the view model's error banner.
    await _viewModel.updateShopImage(
      compressed.bytes,
      fileName: compressed.fileName,
    );
    if (!mounted || _viewModel.isUploadingImage) return;

    if (_viewModel.imageUploadFellBack) {
      showWarningMessage(context, AppStrings.of(context).imageSavedLocally);
    }
  }

  Widget _buildSupportCard() {
    return _settingsCard(
      child: Column(
        children: [
          _settingsRow(
            icon: Icons.feedback_outlined,
            label: context.l10n.t('Feedback'),
            subtitle: context.l10n.t(
              'Report an issue or request a new POS feature',
            ),
            tint: const Color(0xFFF59E0B),
            trailing: Icon(Icons.chevron_right, color: gray, size: 24),
            onTap: _showFeedbackForm,
          ),
          Divider(height: 1, color: border),
          _settingsRow(
            icon: Icons.star_outline,
            label: context.l10n.t('Rate App'),
            subtitle: context.l10n.t(
              'Share your experience with our commerce suite',
            ),
            tint: const Color(0xFFEAB308),
            trailing: Icon(Icons.chevron_right, color: gray, size: 24),
            onTap: _rateApp,
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return _settingsCard(
      child: Column(
        children: [
          _settingsRow(
            icon: Icons.info_outline,
            label: context.l10n.t('About'),
            subtitle: context.l10n.t(
              'Version, release notes & system diagnostics',
            ),
            tint: AppColors.brandPurple,
            trailing: Icon(Icons.chevron_right, color: gray, size: 24),
            onTap: _showAboutDialog,
          ),
          Divider(height: 1, color: border),
          _settingsRow(
            icon: Icons.privacy_tip_outlined,
            label: context.l10n.t('Privacy Policy'),
            subtitle: context.l10n.t(
              'How your inventory and customer data are protected',
            ),
            tint: const Color(0xFF14B8A6),
            trailing: Icon(Icons.chevron_right, color: gray, size: 24),
            onTap: _showPrivacyPolicy,
          ),
          Divider(height: 1, color: border),
          _settingsRow(
            icon: Icons.description_outlined,
            label: context.l10n.t('Terms of Service'),
            subtitle: context.l10n.t(
              'Merchant agreement and marketplace guidelines',
            ),
            tint: const Color(0xFF94A3B8),
            trailing: Icon(Icons.chevron_right, color: gray, size: 24),
            onTap: _showTermsOfService,
          ),
        ],
      ),
    );
  }

  Widget _buildSignOutButton() {
    return Center(
      child: GestureDetector(
        onTap: _signOut,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: red.withValues(alpha: 0.3)),
          ),
          child: Text(
            context.l10n.t('Logout'),
            style: TextStyle(
              color: red,
              fontSize: AppTypography.bodyLargeSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingsCard({required Widget child}) {
    return HoverSpotlight(
      radius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          // Theme-aware: a hardcoded white card stayed white in dark mode while
          // the label colours came from the palette, leaving white text on white.
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: context.palette.cardShadow,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _settingsRow({
    required IconData icon,
    required String label,
    required Widget trailing,
    String? subtitle,
    Color? tint,
    VoidCallback? onTap,
  }) {
    // Tinted icon chip + bold label over a small subtitle, matching the
    // mockup's `w-9 h-9 rounded-xl` row leading.
    final accent = tint ?? titleColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: accent.withValues(alpha: 0.22)),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.t(label),
                    style: TextStyle(
                      fontSize: AppTypography.bodyMediumSize,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: gray,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }

  void _showLanguageSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.t('Select Language'),
                style: TextStyle(
                  fontSize: AppTypography.titleSmallSize,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 16),
              // Autonyms, not English names. A shop owner who cannot read the
              // current UI has no way to find their own language in a list
              // written in languages they cannot read.
              ...AppLanguage.values.map((language) {
                final selected = language.serverValue == _viewModel.language;
                return ListTile(
                  title: Text(
                    language.autonym,
                    style: TextStyle(
                      color: selected ? orange : titleColor,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  trailing: selected ? Icon(Icons.check, color: orange) : null,
                  onTap: () {
                    _viewModel.setLanguage(language.serverValue);
                    // Re-render every screen in the new language immediately.
                    // The notifier is the app-wide source of truth; the server
                    // write above is what makes it survive a reinstall.
                    LocaleNotifier.instance.setLanguage(language);
                    Navigator.pop(ctx);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showShopTypeModal() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                Center(
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 340,
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(ctx).height * 0.86,
                      ),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.l10n.t('Shop Type'),
                                style: TextStyle(
                                  fontSize: AppTypography.titleSmallSize,
                                  fontWeight: FontWeight.w600,
                                  color: titleColor,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => Navigator.pop(ctx),
                                child: Icon(Icons.close, color: gray),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Flexible(
                            child: SingleChildScrollView(
                              child: GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: 16,
                                childAspectRatio: 1.0,
                                physics: const NeverScrollableScrollPhysics(),
                                children: ShopType.values.map((type) {
                                  final selected = type == _viewModel.shopType;
                                  return _shopTypeCard(
                                    type: type,
                                    selected: selected,
                                    onTap: () {
                                      _viewModel.setShopType(type);
                                      setDialogState(() {});
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _shopTypeCard({
    required ShopType type,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? orange : cardBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _shopTypeIcon(type),
              size: 36,
              color: selected ? Colors.white : gray,
            ),
            const SizedBox(height: 8),
            Text(
              _viewModel.shopTypeLabel(type),
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : titleColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _shopTypeIcon(ShopType type) {
    switch (type) {
      case ShopType.shop:
        return Icons.store_outlined;
      case ShopType.service:
        return Icons.home_repair_service_outlined;
      case ShopType.restaurant:
        return Icons.restaurant_outlined;
      case ShopType.store:
        return Icons.warehouse_outlined;
    }
  }

  void _showFeedbackForm() {
    final feedbackController = TextEditingController();
    var feedbackType = FeedbackType.comment;
    var feedbackRating = 5;
    var isSubmitting = false;
    String? validationError;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                context.l10n.t('Feedback'),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              content: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.t('Type'),
                        style: TextStyle(
                          fontSize: AppTypography.labelMediumSize,
                          fontWeight: FontWeight.w500,
                          color: gray,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: FeedbackType.values.map((t) {
                          final isActive = t == feedbackType;
                          return ChoiceChip(
                            label: Text(t.label),
                            selected: isActive,
                            selectedColor: orange,
                            labelStyle: TextStyle(
                              color: isActive ? Colors.white : titleColor,
                              fontWeight: FontWeight.w500,
                            ),
                            onSelected: isSubmitting
                                ? null
                                : (_) {
                                    setDialogState(() {
                                      feedbackType = t;
                                      validationError = null;
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.l10n.t('Rating'),
                        style: TextStyle(
                          fontSize: AppTypography.labelMediumSize,
                          fontWeight: FontWeight.w500,
                          color: gray,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: List.generate(5, (index) {
                          final star = index + 1;
                          final isFilled = star <= feedbackRating;
                          return GestureDetector(
                            onTap: isSubmitting
                                ? null
                                : () {
                                    setDialogState(() {
                                      feedbackRating = star;
                                      validationError = null;
                                    });
                                  },
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                isFilled ? Icons.star : Icons.star_border,
                                size: 32,
                                color: isFilled ? orange : gray,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: feedbackController,
                        maxLines: 5,
                        enabled: !isSubmitting,
                        decoration: InputDecoration(
                          hintText: context.l10n.t('Write your feedback...'),
                          hintStyle: TextStyle(color: gray),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: orange,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      if (validationError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          validationError!,
                          style: const TextStyle(
                            color: red,
                            fontSize: AppTypography.labelSmallSize,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: Text(
                    context.l10n.t('Cancel'),
                    style: TextStyle(color: gray),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final message = feedbackController.text.trim();

                          // The API rejects anything under 3 characters, so catch
                          // it here rather than spending a round trip on it.
                          if (message.length < 3) {
                            setDialogState(() {
                              validationError = context.l10n.t(
                                'Please enter at least 3 characters.',
                              );
                            });
                            return;
                          }

                          setDialogState(() {
                            isSubmitting = true;
                            validationError = null;
                          });

                          final submitted = await _viewModel.submitFeedback(
                            type: feedbackType,
                            message: message,
                            rating: feedbackRating,
                          );

                          if (!ctx.mounted) return;

                          if (submitted) {
                            Navigator.pop(ctx);
                            if (!mounted) return;
                            showSuccessMessage(
                              context,
                              context.l10n.t('Feedback submitted!'),
                            );
                          } else {
                            setDialogState(() {
                              isSubmitting = false;
                              validationError =
                                  _viewModel.errorMessage ??
                                  context.l10n.t('Failed to submit feedback');
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(context.l10n.t('Submit')),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(feedbackController.dispose);
  }

  void _rateApp() {
    showSuccessMessage(context, context.l10n.t('Redirecting to app rating...'));
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            context.l10n.t('About'),
            style: TextStyle(fontWeight: FontWeight.w600, color: titleColor),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _aboutRow(context.l10n.t('App Name'), 'SmartPos'),
              const SizedBox(height: 8),
              _aboutRow(
                context.l10n.t('Version'),
                _viewModel.settings.appVersion,
              ),
              const SizedBox(height: 8),
              _aboutRow(context.l10n.t('Developer'), 'MDRK Mobile Team'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                context.l10n.t('OK'),
                style: TextStyle(color: orange),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _aboutRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: gray, fontSize: AppTypography.bodySmallSize),
        ),
        Text(
          value,
          style: TextStyle(
            color: titleColor,
            fontSize: AppTypography.bodySmallSize,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  void _showPrivacyPolicy() {
    Navigator.of(
      context,
    ).push(AppPageTransitions.fade<void>(const PrivacyPolicyScreen()));
  }

  void _showTermsOfService() {
    Navigator.of(
      context,
    ).push(AppPageTransitions.fade<void>(const TermsOfServiceScreen()));
  }

  void _signOut() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                context.l10n.t('Logout'),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              content: Text(
                context.l10n.t('Are you sure you want to logout?'),
                style: TextStyle(color: gray),
              ),
              actions: [
                TextButton(
                  onPressed: _isLoggingOut ? null : () => Navigator.pop(ctx),
                  child: Text(
                    context.l10n.t('Cancel'),
                    style: TextStyle(color: gray),
                  ),
                ),
                ElevatedButton(
                  onPressed: _isLoggingOut
                      ? null
                      : () async {
                          setDialogState(() => _isLoggingOut = true);
                          await endSession();
                          if (mounted) {
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                              (route) => false,
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isLoggingOut
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: context.palette.surface,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(context.l10n.t('Logout')),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
