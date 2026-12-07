import 'package:equatable/equatable.dart';

/// Membership states the backend stores in `users.status`.
///
/// The server normalises a legacy null status to `active`, so the client never
/// has to guess what an absent value means.
enum MemberStatus { pending, active, rejected }

MemberStatus memberStatusFrom(String? raw) {
  return switch (raw?.trim().toLowerCase()) {
    'pending' => MemberStatus.pending,
    'rejected' => MemberStatus.rejected,
    _ => MemberStatus.active,
  };
}

class ShopMember extends Equatable {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final MemberStatus status;
  final bool isVerified;
  final bool activeStatus;
  final DateTime? joinedAt;

  const ShopMember({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.role = '',
    this.status = MemberStatus.active,
    this.isVerified = false,
    this.activeStatus = true,
    this.joinedAt,
  });

  bool get isPending => status == MemberStatus.pending;
  bool get isOwner => role.trim().toLowerCase() == 'owner';
  bool get isManager => role.trim().toLowerCase() == 'manager';

  ShopMember copyWith({
    String? id,
    String? fullName,
    String? email,
    String? phone,
    String? role,
    MemberStatus? status,
    bool? isVerified,
    bool? activeStatus,
    DateTime? joinedAt,
  }) {
    return ShopMember(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      status: status ?? this.status,
      isVerified: isVerified ?? this.isVerified,
      activeStatus: activeStatus ?? this.activeStatus,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  /// The backend refuses to let a manager edit another manager or the owner.
  /// Mirrored here so the UI does not offer an action that would 403.
  bool isEditableBy(bool actorIsOwner) =>
      actorIsOwner || (!isOwner && !isManager);

  String get roleLabel {
    final normalized = role.trim().toLowerCase();
    if (normalized.isEmpty) return 'Cashier';
    return normalized[0].toUpperCase() + normalized.substring(1);
  }

  @override
  List<Object?> get props => [
    id,
    fullName,
    email,
    phone,
    role,
    status,
    isVerified,
    activeStatus,
    joinedAt,
  ];
}

/// A role the shop can put on a member.
///
/// `manager`, `cashier` and `viewer` are built in; the rest are defined by the
/// owner or a manager from Team & Access. A custom role is a label and grants
/// nothing extra — only the built-in `manager`/`owner` can manage the team.
class ShopRole extends Equatable {
  /// Server id for a custom role; the name itself for a built-in one.
  final String id;
  final String name;
  final String label;
  final bool builtIn;

  const ShopRole({
    required this.id,
    required this.name,
    required this.label,
    this.builtIn = false,
  });

  bool get isManager => name.trim().toLowerCase() == 'manager';

  String get displayLabel {
    final trimmed = label.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (name.trim().isEmpty) return 'Cashier';
    return name[0].toUpperCase() + name.substring(1);
  }

  @override
  List<Object?> get props => [id, name, label, builtIn];
}

/// The three roles every shop starts with. Also the fallback when an older
/// server does not send a `roles` list yet.
const List<ShopRole> kBuiltInShopRoles = [
  ShopRole(id: 'manager', name: 'manager', label: 'Manager', builtIn: true),
  ShopRole(id: 'cashier', name: 'cashier', label: 'Cashier', builtIn: true),
  ShopRole(id: 'viewer', name: 'viewer', label: 'Viewer', builtIn: true),
];

/// The lists the team screen needs, in the shape the endpoint answers.
class TeamSnapshot extends Equatable {
  final List<ShopMember> pending;
  final List<ShopMember> members;
  final List<ShopRole> roles;
  final int pendingCount;
  final int activeCount;

  const TeamSnapshot({
    this.pending = const [],
    this.members = const [],
    this.roles = kBuiltInShopRoles,
    this.pendingCount = 0,
    this.activeCount = 0,
  });

  TeamSnapshot copyWith({
    List<ShopMember>? pending,
    List<ShopMember>? members,
    List<ShopRole>? roles,
    int? pendingCount,
    int? activeCount,
  }) {
    return TeamSnapshot(
      pending: pending ?? this.pending,
      members: members ?? this.members,
      roles: roles ?? this.roles,
      pendingCount: pendingCount ?? this.pendingCount,
      activeCount: activeCount ?? this.activeCount,
    );
  }

  @override
  List<Object?> get props => [
    pending,
    members,
    roles,
    pendingCount,
    activeCount,
  ];
}
