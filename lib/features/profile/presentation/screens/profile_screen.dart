import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/app_strings.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:image_picker/image_picker.dart';
import 'package:posfrontend/shared/services/profile_image_service.dart';
import 'package:posfrontend/core/utils/image_compressor.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';
import 'package:posfrontend/shared/widgets/custom_back_button.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';
import 'package:posfrontend/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posfrontend/features/profile/presentation/viewmodels/profile_view_model.dart';
import 'package:posfrontend/features/shop/data/repositories/shop_api_repository_impl.dart';
import 'package:posfrontend/shared/repositories/imgbb_repository_impl.dart';
import 'package:posfrontend/shared/widgets/profile_image_notifier.dart';
import 'package:posfrontend/shared/widgets/premium_image_upload.dart';
import 'package:posfrontend/shared/widgets/refreshable_body.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileViewModel _viewModel;
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  bool _uploadingImage = false;

  /// 0.0–1.0 while the avatar uploads, null while compressing. Drives the
  /// determinate bar so a slow connection shows movement instead of a stall.
  double? _imageProgress;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _socialController = TextEditingController();
  final _roleController = TextEditingController();
  final _addressController = TextEditingController();
  final _statusController = TextEditingController();
  final _nrcNoController = TextEditingController();
  final _billingWayController = TextEditingController();
  final _dobController = TextEditingController();
  final _genderController = TextEditingController();
  final _typeController = TextEditingController();

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  final _shopNameController = TextEditingController();
  final _shopTypeController = TextEditingController();
  final _shopAddressController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _ownerEmailController = TextEditingController();
  final _ownerPhoneController = TextEditingController();

  /// The accordion sections that are currently expanded. Empty on purpose: the
  /// screen opens showing only the four headers, and each one expands on tap.
  final _openSections = <String>{};

  // Brightness-dependent tokens, so the same screen serves light and dark.
  AppPalette get _p => context.palette;

  /// The one purple the app's actions are painted in — the welcome screen's
  /// `Get started` button, the product prices, Add to Cart and the sale buttons.
  /// Held as a pair so the save button's gradient is that purple ramp rather
  /// than the theme's violet fading into a darker violet.
  Color get primary => AppColors.brandPurple;
  Color get primaryLight => AppColors.brandPurpleDark;
  Color get borderColor => _p.border;
  Color get labelColor => _p.textPrimary;
  Color get hintColor => _p.textSecondary;

  @override
  void initState() {
    super.initState();
    _viewModel = ProfileViewModel(
      repository: ProfileRepositoryImpl(),
      shopRepository: ShopApiRepositoryImpl(),
    );
    _viewModel.addListener(_onViewModelChange);
    _viewModel.loadProfile();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shopId = AuthScope.userOf(context)?.shopId ?? '';
    _viewModel.loadShop(shopId);
  }

  void _onViewModelChange() {
    final p = _viewModel.profile;
    if (p != null && mounted) {
      _nameController.text = _viewModel.name;
      _emailController.text = _viewModel.email;
      _phoneController.text = _viewModel.phone;
      _socialController.text = _viewModel.social;
      _roleController.text = _viewModel.role;
      _addressController.text = _viewModel.address;
      _statusController.text = _viewModel.status;
      _nrcNoController.text = _viewModel.nrcNo;
      _billingWayController.text = _viewModel.billingWay;
      _dobController.text = _viewModel.dateOfBirth;
      _genderController.text = _viewModel.gender;
      _typeController.text = _viewModel.type;
      if (_viewModel.imageUrl.isNotEmpty) {
        ProfileImageNotifier.instance.update(_viewModel.imageUrl);
      }
    }
    if (_viewModel.shop != null && mounted) {
      _shopNameController.text = _viewModel.shopName;
      _shopTypeController.text = _viewModel.shopType;
      _shopAddressController.text = _viewModel.shopAddress;
      _ownerNameController.text = _viewModel.ownerName;
      _ownerEmailController.text = _viewModel.ownerEmail;
      _ownerPhoneController.text = _viewModel.ownerPhone;
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onViewModelChange);
    _viewModel.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _socialController.dispose();
    _roleController.dispose();
    _addressController.dispose();
    _statusController.dispose();
    _nrcNoController.dispose();
    _billingWayController.dispose();
    _dobController.dispose();
    _genderController.dispose();
    _typeController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _shopNameController.dispose();
    _shopTypeController.dispose();
    _shopAddressController.dispose();
    _ownerNameController.dispose();
    _ownerEmailController.dispose();
    _ownerPhoneController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_uploadingImage) return;
    final xfile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (xfile == null) return;
    if (!mounted) return;
    setState(() {
      _uploadingImage = true;
      // Null means "busy but unmeasurable": the compression below has no
      // progress to report, and the bar sweeps for it rather than being absent.
      _imageProgress = null;
    });
    try {
      // The avatar is rendered at ~88dp; uploading the camera original would
      // store megabytes for a picture shown the size of a coin.
      final compressed = await compressImage(xfile, maxEdge: 800);
      if (compressed.oversized && mounted) {
        // Said before the upload rather than after it: the point is the wait
        // the user is now in for.
        showWarningMessage(context, AppStrings.of(context).photoNotOptimized);
      }
      // Compression finished; the rest of the wait is bytes on the wire.
      if (mounted) setState(() => _imageProgress = 0);
      final result = await ImgbbRepositoryImpl().uploadImage(
        compressed.bytes,
        fileName: compressed.fileName,
        onProgress: (sent, total) {
          if (total <= 0 || !mounted) return;
          setState(() => _imageProgress = (sent / total).clamp(0.0, 1.0));
        },
      );
      if (!mounted) return;
      _viewModel.setImageUrl(result.url);
      // Routed through the service so the app bar and drawer pick the new photo
      // up too, and so it survives a refresh.
      await ProfileImageService.remember(result.url);
      final success = await _viewModel.saveProfile();
      if (success && mounted) {
        // An upload that only reached the shop server because ImgBB did not is
        // the more important half of this message: the save worked, but the
        // file exists on one machine only, so it takes the place of the plain
        // success toast.
        if (result.fellBack) {
          showStoredLocallyWarning(context, result);
        } else {
          showSuccessSnackBar(context, 'Profile updated successfully');
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingImage = false;
          _imageProgress = null;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_viewModel.isSaving) return;
    final success = await _viewModel.saveProfile();
    if (success && mounted) {
      showSuccessSnackBar(context, 'Profile updated successfully');
    }
  }

  Future<void> _saveShop() async {
    if (_viewModel.isSavingShop) return;
    _viewModel.setShopName(_shopNameController.text);
    _viewModel.setShopType(_shopTypeController.text);
    _viewModel.setShopAddress(_shopAddressController.text);
    _viewModel.setOwnerName(_ownerNameController.text);
    _viewModel.setOwnerEmail(_ownerEmailController.text);
    _viewModel.setOwnerPhone(_ownerPhoneController.text);
    final success = await _viewModel.saveShop();
    if (success && mounted) {
      showSuccessSnackBar(context, 'Shop updated successfully');
    }
  }

  List<Widget> _buildShopFields() {
    final user = AuthScope.userOf(context);
    final isOwner = user?.isOwner ?? false;

    if (!isOwner) {
      return [
        _shopInfoRow(
          icon: Icons.store_outlined,
          label: context.l10n.t('Shop Name'),
          value: _viewModel.shop?.name ?? '-',
        ),
        const SizedBox(height: 10),
        _shopInfoRow(
          icon: Icons.category_outlined,
          label: context.l10n.t('Shop Type'),
          value: _viewModel.shop?.type ?? '-',
        ),
        const SizedBox(height: 10),
        _shopInfoRow(
          icon: Icons.location_on_outlined,
          label: context.l10n.t('Address'),
          value: _viewModel.shop?.physicalAddress ?? '-',
        ),
        const SizedBox(height: 10),
        _shopInfoRow(
          icon: Icons.person_outline,
          label: context.l10n.t('Owner'),
          value: _viewModel.shop?.ownerInformation.name ?? '-',
        ),
        const SizedBox(height: 10),
        _shopInfoRow(
          icon: Icons.email_outlined,
          label: context.l10n.t('Owner Email'),
          value: _viewModel.shop?.ownerInformation.email ?? '-',
        ),
        const SizedBox(height: 10),
        _shopInfoRow(
          icon: Icons.phone_outlined,
          label: context.l10n.t('Owner Phone'),
          value: _viewModel.shop?.ownerInformation.phone ?? '-',
        ),
      ];
    }

    return [
      _shopField(
        controller: _shopNameController,
        label: context.l10n.t('Shop Name'),
        icon: Icons.store_outlined,
      ),
      const SizedBox(height: 12),
      _shopField(
        controller: _shopTypeController,
        label: context.l10n.t('Shop Type'),
        icon: Icons.category_outlined,
      ),
      const SizedBox(height: 12),
      _shopField(
        controller: _shopAddressController,
        label: context.l10n.t('Address'),
        icon: Icons.location_on_outlined,
      ),
      const SizedBox(height: 12),
      _shopField(
        controller: _ownerNameController,
        label: context.l10n.t('Owner Name'),
        icon: Icons.person_outline,
      ),
      const SizedBox(height: 12),
      _shopField(
        controller: _ownerEmailController,
        label: context.l10n.t('Owner Email'),
        icon: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
      ),
      const SizedBox(height: 12),
      _shopField(
        controller: _ownerPhoneController,
        label: context.l10n.t('Owner Phone'),
        icon: Icons.phone_outlined,
        keyboardType: TextInputType.phone,
      ),
      const SizedBox(height: 16),
      if (_viewModel.hasError)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _viewModel.errorMessage!,
            style: TextStyle(
              color: _p.dangerFg,
              fontSize: AppTypography.labelMediumSize,
            ),
          ),
        ),
      _gradientButton(
        label: context.l10n.t('Save Shop'),
        icon: Icons.store_outlined,
        loading: _viewModel.isSavingShop,
        onTap: _saveShop,
      ),
    ];
  }

  Widget _shopField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: AppTypography.bodySmallSize,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: _inputDecoration(
            hint: context.l10n
                .t('Enter {v1}')
                .replaceAll('{v1}', (label.toLowerCase()).toString()),
            icon: icon,
          ),
        ),
      ],
    );
  }

  void _showChangePasswordDialog() {
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
    _obscureCurrent = true;
    _obscureNew = true;
    _obscureConfirm = true;
    _viewModel.resetError();
    _viewModel.clearAllFieldErrors();

    showDialog(
      context: context,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            return StatefulBuilder(
              builder: (ctx, setDialogState) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    context.l10n.t('Change Password'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                  content: SizedBox(
                    width: 380,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: _currentPasswordController,
                            obscureText: _obscureCurrent,
                            decoration: InputDecoration(
                              hintText: context.l10n.t('Current password'),
                              errorText: _viewModel.getFieldError(
                                'currentPassword',
                              ),
                              hintStyle: TextStyle(color: hintColor),
                              prefixIcon: Icon(
                                Icons.lock_outline,
                                color: primary,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Toggle password visibility',
                                icon: Icon(
                                  _obscureCurrent
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: hintColor,
                                  size: 20,
                                ),
                                onPressed: () => setDialogState(
                                  () => _obscureCurrent = !_obscureCurrent,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: primary,
                                  width: 1.5,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _newPasswordController,
                            obscureText: _obscureNew,
                            decoration: InputDecoration(
                              hintText: context.l10n.t('New password'),
                              errorText: _viewModel.getFieldError(
                                'newPassword',
                              ),
                              hintStyle: TextStyle(color: hintColor),
                              prefixIcon: Icon(
                                Icons.lock_outline,
                                color: primary,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Toggle password visibility',
                                icon: Icon(
                                  _obscureNew
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: hintColor,
                                  size: 20,
                                ),
                                onPressed: () => setDialogState(
                                  () => _obscureNew = !_obscureNew,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: primary,
                                  width: 1.5,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmPasswordController,
                            obscureText: _obscureConfirm,
                            decoration: InputDecoration(
                              hintText: context.l10n.t('Confirm new password'),
                              errorText: _viewModel.getFieldError(
                                'confirmPassword',
                              ),
                              hintStyle: TextStyle(color: hintColor),
                              prefixIcon: Icon(
                                Icons.lock_outline,
                                color: primary,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Toggle password visibility',
                                icon: Icon(
                                  _obscureConfirm
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: hintColor,
                                  size: 20,
                                ),
                                onPressed: () => setDialogState(
                                  () => _obscureConfirm = !_obscureConfirm,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: primary,
                                  width: 1.5,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        context.l10n.t('Cancel'),
                        style: TextStyle(color: hintColor),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _viewModel.isChangingPassword
                          ? null
                          : () async {
                              final success = await _viewModel.changePassword(
                                currentPassword:
                                    _currentPasswordController.text,
                                newPassword: _newPasswordController.text,
                                confirmPassword:
                                    _confirmPasswordController.text,
                              );
                              if (success && ctx.mounted) {
                                Navigator.pop(ctx);
                                if (mounted) {
                                  showSuccessSnackBar(
                                    context,
                                    'Password changed successfully',
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      child: _viewModel.isChangingPassword
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(context.l10n.t('Change Password')),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _viewModel.dateOfBirth.isNotEmpty
          ? DateTime.tryParse(_viewModel.dateOfBirth) ?? DateTime(2000)
          : DateTime(2000),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      final formatted =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      _viewModel.setDateOfBirth(formatted);
      _dobController.text = formatted;
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    String? errorText,
    IconData? icon,
    Widget? suffixIcon,
    bool readOnly = false,
  }) {
    return InputDecoration(
      hintText: hint,
      errorText: errorText,
      hintStyle: TextStyle(
        color: hintColor,
        fontSize: AppTypography.bodySmallSize,
      ),
      prefixIcon: icon != null ? Icon(icon, color: primary, size: 20) : null,
      suffixIcon: suffixIcon,
      filled: true,
      // Theme-aware fill: a hardcoded white field kept white in dark mode while
      // the typed text came from the light-on-dark text theme.
      fillColor: _p.surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  Future<void> _refresh() async {
    final shopId = AuthScope.userOf(context)?.shopId ?? '';
    await Future.wait([_viewModel.loadProfile(), _viewModel.loadShop(shopId)]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final loading = _viewModel.isLoading;
        final saving = _viewModel.isSaving;
        final errors = _viewModel.fieldErrors;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: loading && _viewModel.profile == null
                ? Center(child: CircularProgressIndicator(color: primary))
                : Column(
                    children: [
                      _buildTopBar(),
                      Expanded(
                        child: RefreshableBody(
                          onRefresh: _refresh,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildProfileHeader(),
                                      const SizedBox(height: 24),
                                      _sectionCard(
                                        icon: Icons.person_outline,
                                        title: 'Personal Information',
                                        open: _isOpen('personal'),
                                        onToggle: () =>
                                            _toggleSection('personal'),
                                        children: [
                                          _buildTextField(
                                            controller: _nameController,
                                            label: context.l10n.t('Full Name'),
                                            icon: Icons.person_outline,
                                            errorText: errors['name'],
                                            onChanged: _viewModel.setName,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _emailController,
                                            label: context.l10n.t('Email'),
                                            icon: Icons.email_outlined,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                            errorText: errors['email'],
                                            onChanged: _viewModel.setEmail,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _phoneController,
                                            label: context.l10n.t('Phone'),
                                            icon: Icons.phone_outlined,
                                            keyboardType: TextInputType.phone,
                                            onChanged: _viewModel.setPhone,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _socialController,
                                            label: context.l10n.t(
                                              'Social Media',
                                            ),
                                            icon: Icons.link,
                                            onChanged: _viewModel.setSocial,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      _sectionCard(
                                        icon:
                                            Icons.admin_panel_settings_outlined,
                                        title: 'Account Details',
                                        open: _isOpen('account'),
                                        onToggle: () =>
                                            _toggleSection('account'),
                                        children: [
                                          _buildTextField(
                                            controller: _typeController,
                                            label: context.l10n.t('Type'),
                                            icon: Icons.category_outlined,
                                            onChanged: _viewModel.setType,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _roleController,
                                            label: context.l10n.t('Role'),
                                            icon: Icons
                                                .admin_panel_settings_outlined,
                                            // Roles are assigned from Team &
                                            // Access, never from the user's own
                                            // profile. The server already drops
                                            // `role` from this update.
                                            readOnly: true,
                                            suffixIcon: Icon(
                                              Icons.lock_outline,
                                              size: 18,
                                              color: _p.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _nrcNoController,
                                            label: context.l10n.t('NRC No'),
                                            icon: Icons.badge_outlined,
                                            onChanged: _viewModel.setNrcNo,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _billingWayController,
                                            label: context.l10n.t(
                                              'Billing Way for Service',
                                            ),
                                            icon: Icons.receipt_long_outlined,
                                            onChanged: _viewModel.setBillingWay,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      _sectionCard(
                                        icon: Icons.badge_outlined,
                                        title: 'Personal Details',
                                        open: _isOpen('details'),
                                        onToggle: () =>
                                            _toggleSection('details'),
                                        children: [
                                          _buildTextField(
                                            controller: _dobController,
                                            label: context.l10n.t(
                                              'Date of Birth',
                                            ),
                                            icon: Icons.cake_outlined,
                                            readOnly: true,
                                            onTap: _pickDob,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _genderController,
                                            label: context.l10n.t('Gender'),
                                            icon: Icons.wc_outlined,
                                            onChanged: _viewModel.setGender,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTextField(
                                            controller: _addressController,
                                            label: context.l10n.t('Address'),
                                            icon: Icons.location_on_outlined,
                                            maxLines: 2,
                                            onChanged: _viewModel.setAddress,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      _sectionCard(
                                        icon: Icons.store_outlined,
                                        title: 'About Shop',
                                        open: _isOpen('shop'),
                                        onToggle: () => _toggleSection('shop'),
                                        children: _buildShopFields(),
                                      ),
                                      const SizedBox(height: 24),
                                      _gradientButton(
                                        label: context.l10n.t(
                                          'Change Password',
                                        ),
                                        icon: Icons.vpn_key_outlined,
                                        loading: false,
                                        onTap: _showChangePasswordDialog,
                                      ),
                                      const SizedBox(height: 32),
                                      if (_viewModel.hasError)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          child: Text(
                                            _viewModel.errorMessage!,
                                            style: TextStyle(
                                              color: _p.dangerFg,
                                              fontSize:
                                                  AppTypography.labelMediumSize,
                                            ),
                                          ),
                                        ),
                                      _gradientButton(
                                        label: context.l10n.t('Save Profile'),
                                        icon: Icons.save_outlined,
                                        loading: saving,
                                        onTap: _save,
                                      ),
                                      const SizedBox(height: 24),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: _p.surface,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        children: [
          const CustomBackButton(),
          Expanded(
            child: Center(
              child: Text(
                context.l10n.t('My Profile'),
                style: TextStyle(
                  color: labelColor,
                  fontSize: AppTypography.titleSmallSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    final image = _viewModel.imageUrl;
    return Center(
      child: Column(
        children: [
          PremiumAvatarUpload(
            onTap: _uploadingImage ? null : _pickImage,
            isBusy: _uploadingImage,
            progress: _imageProgress,
            imageUrl: image,
            radius: 54,
            // No custom `image:` widget. Passing one was what caused the black
            // avatar: `PremiumAvatarUpload` treats any non-null `image` as
            // "loaded", so the fallback glyph was suppressed -- and the widget
            // passed here returned a zero-size transparent box on error, which
            // painted as an empty dark circle. Left to render `imageUrl` it goes
            // through `CachedProductImage`, which retries and then falls back to
            // the icon.
          ),
          const SizedBox(height: 12),
          Text(
            _viewModel.name.isNotEmpty ? _viewModel.name : 'Your Name',
            style: TextStyle(
              fontSize: AppTypography.titleMediumSize,
              fontWeight: FontWeight.bold,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _viewModel.email.isNotEmpty ? _viewModel.email : 'your@email.com',
            style: TextStyle(
              fontSize: AppTypography.bodySmallSize,
              color: hintColor,
            ),
          ),
        ],
      ),
    );
  }

  void _toggleSection(String id) => setState(() {
    if (!_openSections.remove(id)) _openSections.add(id);
  });

  bool _isOpen(String id) => _openSections.contains(id);

  /// A collapsible card that heads one group of fields. The whole header row
  /// is the tap target, so the icon, the title and the chevron all toggle the
  /// section together.
  Widget _sectionCard({
    required IconData icon,
    required String title,
    required bool open,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: _p.cardShadow,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.t(title),
                      style: TextStyle(
                        fontSize: AppTypography.bodyMediumSize,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      size: 24,
                      color: hintColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: open
                  ? const EdgeInsets.fromLTRB(16, 0, 16, 16)
                  : EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: open ? children : const <Widget>[],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shopInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, color: primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmallSize,
                    color: hintColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmallSize,
                    color: labelColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    String? errorText,
    TextInputType? keyboardType,
    bool obscureText = false,
    bool readOnly = false,
    int maxLines = 1,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
    VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: AppTypography.bodySmallSize,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          readOnly: readOnly,
          maxLines: maxLines,
          onChanged: onChanged,
          onTap: onTap,
          decoration: _inputDecoration(
            hint: context.l10n
                .t('Enter {v1}')
                .replaceAll('{v1}', (label.toLowerCase()).toString()),
            errorText: errorText,
            icon: icon,
            suffixIcon: suffixIcon,
            readOnly: readOnly,
          ),
        ),
      ],
    );
  }

  Widget _gradientButton({
    required String label,
    required IconData icon,
    required bool loading,
    required VoidCallback? onTap,
  }) {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, primaryLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: loading ? null : onTap,
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppTypography.bodyLargeSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
