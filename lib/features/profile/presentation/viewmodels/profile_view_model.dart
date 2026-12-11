import 'package:posfrontend/core/base/base_view_model.dart';
import 'package:posfrontend/core/base/form_validation_mixin.dart';
import 'package:posfrontend/core/network/api_client.dart';
import 'package:posfrontend/core/network/media_url.dart';
import 'package:posfrontend/core/utils/error_handler.dart';
import 'package:posfrontend/features/profile/domain/entities/profile.dart';
import 'package:posfrontend/features/profile/domain/repositories/profile_repository.dart';
import 'package:posfrontend/features/shop/domain/entities/shop.dart';
import 'package:posfrontend/features/shop/domain/repositories/shop_repository.dart';

class ProfileViewModel extends BaseViewModel with FormValidationMixin {
  final ProfileRepository _repository;
  final ShopApiRepository _shopRepository;

  ProfileViewModel({
    required ProfileRepository repository,
    required ShopApiRepository shopRepository,
  }) : _repository = repository,
       _shopRepository = shopRepository;

  ProfileEntity? _profile;
  ProfileEntity? get profile => _profile;

  String _name = '';
  String _email = '';
  String _phone = '';
  String _social = '';
  String _role = '';
  String _address = '';
  String _status = '';
  String _nrcNo = '';
  String _billingWay = '';
  String _dateOfBirth = '';
  String _gender = '';
  String _type = '';
  String _imageUrl = '';

  String get name => _name;
  String get email => _email;
  String get phone => _phone;
  String get social => _social;
  String get role => _role;
  String get address => _address;
  String get status => _status;
  String get nrcNo => _nrcNo;
  String get billingWay => _billingWay;
  String get dateOfBirth => _dateOfBirth;
  String get gender => _gender;
  String get type => _type;
  String get imageUrl => _imageUrl;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  bool _isChangingPassword = false;
  bool get isChangingPassword => _isChangingPassword;

  Shop? _shop;
  Shop? get shop => _shop;

  String _shopName = '';
  String _shopType = '';
  String _shopAddress = '';
  String _ownerName = '';
  String _ownerEmail = '';
  String _ownerPhone = '';

  String get shopName => _shopName;
  String get shopType => _shopType;
  String get shopAddress => _shopAddress;
  String get ownerName => _ownerName;
  String get ownerEmail => _ownerEmail;
  String get ownerPhone => _ownerPhone;

  bool _isSavingShop = false;
  bool get isSavingShop => _isSavingShop;

  void setShopName(String v) => _shopName = v;
  void setShopType(String v) => _shopType = v;
  void setShopAddress(String v) => _shopAddress = v;
  void setOwnerName(String v) => _ownerName = v;
  void setOwnerEmail(String v) => _ownerEmail = v;
  void setOwnerPhone(String v) => _ownerPhone = v;

  void _populateShopFields() {
    if (_shop == null) return;
    _shopName = _shop!.name;
    _shopType = _shop!.type;
    _shopAddress = _shop!.physicalAddress ?? '';
    _ownerName = _shop!.ownerInformation.name;
    _ownerEmail = _shop!.ownerInformation.email;
    _ownerPhone = _shop!.ownerInformation.phone;
  }

  void setName(String v) => _name = v;
  void setEmail(String v) => _email = v;
  void setPhone(String v) => _phone = v;
  void setSocial(String v) => _social = v;
  void setRole(String v) => _role = v;
  void setAddress(String v) => _address = v;
  void setStatus(String v) => _status = v;
  void setNrcNo(String v) => _nrcNo = v;
  void setBillingWay(String v) => _billingWay = v;
  void setDateOfBirth(String v) => _dateOfBirth = v;
  void setGender(String v) => _gender = v;
  void setType(String v) => _type = v;
  void setImageUrl(String v) => _imageUrl = v;

  Future<void> loadShop(String shopId) async {
    if (shopId.isEmpty) return;
    try {
      _shop = await _shopRepository.getShopById(shopId);
      _populateShopFields();
      notifyListeners();
    } catch (_) {
      // Shop load failure is non-critical
    }
  }

  Future<bool> saveShop() async {
    if (_shop == null) return false;

    _isSavingShop = true;
    resetError();
    notifyListeners();

    try {
      final updated = _shop!.copyWith(
        name: _shopName.trim(),
        type: _shopType.trim(),
        physicalAddress: _shopAddress.trim().isEmpty
            ? null
            : _shopAddress.trim(),
        ownerInformation: OwnerInformation(
          name: _ownerName.trim(),
          email: _ownerEmail.trim(),
          phone: _ownerPhone.trim(),
        ),
      );
      _shop = await _shopRepository.updateShop(_shop!.id!, updated);
      _populateShopFields();
      return true;
    } on ApiException catch (e) {
      setError(e.message);
      return false;
    } catch (e) {
      setError(formatApiError(e));
      return false;
    } finally {
      _isSavingShop = false;
      notifyListeners();
    }
  }

  Future<void> loadProfile() async {
    setLoading(true);
    resetError();
    try {
      _profile = await _repository.getProfile();
      _populateFields();
    } on ApiException catch (e) {
      setError(e.message);
    } catch (e) {
      setError(formatApiError(e));
    } finally {
      setLoading(false);
    }
  }

  void _populateFields() {
    if (_profile == null) return;
    _name = _profile!.fullName;
    _email = _profile!.email;
    _phone = _profile!.phone;
    _social = _profile!.social;
    _role = _profile!.role;
    _address = _profile!.address;
    _status = _profile!.status;
    _nrcNo = _profile!.nrcNo;
    _billingWay = _profile!.billingWay;
    _dateOfBirth = _profile!.dateOfBirth;
    _gender = _profile!.gender;
    _type = _profile!.type;
    // Resolved against the API origin: an avatar stored as a backend-relative
    // path (`/uploads/...`) or written with the *uploading* device's LAN host is
    // unresolvable from any other device, and the profile widget would then
    // render its fallback. ImgBB URLs pass through untouched.
    _imageUrl = resolveMediaUrl(_profile!.image) ?? _profile!.image;
    notifyListeners();
  }

  Future<bool> saveProfile() async {
    clearAllFieldErrors();
    if (_name.trim().isEmpty) {
      setFieldError('name', 'Name is required');
    }
    if (_email.trim().isEmpty) {
      setFieldError('email', 'Email is required');
    } else if (!isValidEmail(_email)) {
      setFieldError('email', 'Enter a valid email');
    }
    notifyListeners();

    if (fieldErrors.isNotEmpty) return false;

    _isSaving = true;
    resetError();
    notifyListeners();

    try {
      _profile = await _repository.updateProfile({
        'name': _name.trim(),
        'email': _email.trim(),
        'phone': _phone,
        'social': _social,
        'role': _role,
        'address': _address,
        'status': _status,
        'nrc_no': _nrcNo,
        'billing_way': _billingWay,
        'date_of_birth': _dateOfBirth,
        'gender': _gender,
        'type': _type,
        'image': _imageUrl,
      });
      return true;
    } on ApiException catch (e) {
      setError(e.message);
      return false;
    } catch (e) {
      setError(formatApiError(e));
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    clearAllFieldErrors();
    if (currentPassword.isEmpty) {
      setFieldError('currentPassword', 'Current password is required');
    }
    if (newPassword.isEmpty) {
      setFieldError('newPassword', 'New password is required');
    } else if (newPassword.length < 6) {
      setFieldError('newPassword', 'Password must be at least 6 characters');
    }
    if (confirmPassword.isEmpty) {
      setFieldError('confirmPassword', 'Confirm password is required');
    } else if (newPassword != confirmPassword) {
      setFieldError('confirmPassword', 'Passwords do not match');
    }
    notifyListeners();

    if (fieldErrors.isNotEmpty) return false;

    _isChangingPassword = true;
    resetError();
    notifyListeners();

    try {
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      return true;
    } on ApiException catch (_) {
      setFieldError('currentPassword', 'Current password is wrong');
      notifyListeners();
      return false;
    } catch (_) {
      setFieldError('currentPassword', 'Current password is wrong');
      notifyListeners();
      return false;
    } finally {
      _isChangingPassword = false;
      notifyListeners();
    }
  }
}
