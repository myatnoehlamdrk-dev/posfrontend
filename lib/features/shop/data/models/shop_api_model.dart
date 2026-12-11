import 'package:posfrontend/core/network/media_url.dart';
import 'package:posfrontend/features/shop/domain/entities/shop.dart';

class ShopApiModel {
  final String? id;
  final String? logoUrl;
  final String? logoData;
  final String? name;
  final String? type;
  final String? physicalAddress;
  final OwnerInformationModel ownerInformation;

  const ShopApiModel({
    this.id,
    this.logoUrl,
    this.logoData,
    this.name,
    this.type,
    this.physicalAddress,
    required this.ownerInformation,
  });

  factory ShopApiModel.fromJson(Map<String, dynamic> json) {
    return ShopApiModel(
      id: json['id']?.toString(),
      logoData: json['logoData'] as String?,
      logoUrl: resolveMediaUrl(json['logoUrl'] as String?),
      name: json['name'] as String?,
      type: json['type'] as String?,
      physicalAddress: json['physicalAddress'] as String?,
      ownerInformation: OwnerInformationModel.fromJson(
        (json['ownerInformation'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'logoData': logoData,
    'logoUrl': logoUrl,
    'name': name,
    'type': type,
    'physicalAddress': physicalAddress,
    'ownerInformation': ownerInformation.toJson(),
  };

  Map<String, dynamic> toApiJson() => {
    'id': id,
    'logoUrl': logoUrl,
    'name': name,
    'type': type,
    'physicalAddress': physicalAddress,
    // Owner details are derived by the server from the signed-in account when
    // they are absent. Only send them when the client actually has values
    // (for example, an owner profile edit).
    if (ownerInformation.hasValue)
      'ownerInformation': ownerInformation.toJson(),
  };

  ShopEntity toEntity() {
    return ShopEntity(
      id: id,
      logoData: logoData,
      logoUrl: logoUrl,
      name: name ?? '',
      type: type ?? '',
      physicalAddress: physicalAddress,
      ownerInformation: OwnerInformationEntity(
        name: ownerInformation.name,
        email: ownerInformation.email,
        phone: ownerInformation.phone,
      ),
    );
  }

  factory ShopApiModel.fromEntity(ShopEntity entity) {
    return ShopApiModel(
      id: entity.id,
      logoData: entity.logoData,
      logoUrl: entity.logoUrl,
      name: entity.name,
      type: entity.type,
      physicalAddress: entity.physicalAddress,
      ownerInformation: OwnerInformationModel(
        name: entity.ownerInformation.name,
        email: entity.ownerInformation.email,
        phone: entity.ownerInformation.phone,
      ),
    );
  }
}

class OwnerInformationModel {
  final String name;
  final String email;
  final String phone;

  const OwnerInformationModel({
    required this.name,
    required this.email,
    required this.phone,
  });

  bool get hasValue =>
      name.trim().isNotEmpty ||
      email.trim().isNotEmpty ||
      phone.trim().isNotEmpty;

  factory OwnerInformationModel.fromJson(Map<String, dynamic> json) {
    return OwnerInformationModel(
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'email': email,
    'phone': phone,
  };
}
