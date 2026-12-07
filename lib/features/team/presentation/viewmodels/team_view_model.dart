import 'package:posfrontend/core/base/base_view_model.dart';
import 'package:posfrontend/features/team/domain/entities/shop_member.dart';
import 'package:posfrontend/features/team/domain/usecases/team_usecases.dart';

/// State for the Team & Access screen.
///
/// The actor's `isOwner` is injected by the screen from the cached session
/// rather than fetched: it only decides which actions are offered, and the
/// backend independently enforces the same rule. Hiding a button is a courtesy,
/// not the permission check.
class TeamViewModel extends BaseViewModel {
  final GetTeamMembersUseCase _getMembers;
  final ApproveMemberUseCase _approve;
  final RejectMemberUseCase _reject;
  final UpdateMemberUseCase _update;
  final RemoveMemberUseCase _remove;
  final CreateShopRoleUseCase _createRole;
  final DeleteShopRoleUseCase _deleteRole;

  final bool isOwner;

  TeamViewModel({
    required GetTeamMembersUseCase getMembers,
    required ApproveMemberUseCase approve,
    required RejectMemberUseCase reject,
    required UpdateMemberUseCase update,
    required RemoveMemberUseCase remove,
    required CreateShopRoleUseCase createRole,
    required DeleteShopRoleUseCase deleteRole,
    this.isOwner = false,
  }) : _getMembers = getMembers,
       _approve = approve,
       _reject = reject,
       _update = update,
       _remove = remove,
       _createRole = createRole,
       _deleteRole = deleteRole;

  TeamSnapshot? _snapshot;
  TeamSnapshot? get snapshot => _snapshot;

  String? _busyMemberId;
  String? _busyAction;

  /// True while any member action is running. The page shows a slim progress
  /// bar for it so the loading state is visible even if the card is scrolled.
  bool get isActing => _busyMemberId != null;

  /// True while an action is running on this member. The card uses it to
  /// disable every control, so two requests cannot race each other.
  bool isMemberBusy(String userId) => _busyMemberId == userId;

  /// True while the specific action (approve, reject, role, toggle, remove)
  /// is running on this member. The matching button shows the spinner.
  bool isMemberActionLoading(String userId, String action) =>
      _busyMemberId == userId && _busyAction == action;

  /// The catalogue the role pickers offer. Falls back to the built-in three
  /// before the first load, or if an older server omits the list.
  List<ShopRole> get roles => _snapshot?.roles ?? kBuiltInShopRoles;

  String _query = '';
  String get query => _query;

  void setQuery(String value) => _query = value;

  Future<void> load() async {
    final result = await runAsync(
      (_) => _getMembers(const TeamQueryParams()),
      showLoading: _snapshot == null,
    );
    if (result != null) _snapshot = result;
  }

  Future<bool> approve(String userId, String role) => _mutateMember(
    userId: userId,
    action: 'approve',
    request: () => _approve(ApproveMemberParams(userId: userId, role: role)),
    optimistic: (snapshot) {
      final pending = List<ShopMember>.of(snapshot.pending);
      final index = pending.indexWhere((member) => member.id == userId);
      if (index < 0) return snapshot;

      final member = pending.removeAt(index);
      final members = List<ShopMember>.of(snapshot.members);
      final memberIndex = members.indexWhere((entry) => entry.id == userId);
      final approved = member.copyWith(
        role: role,
        status: MemberStatus.active,
        activeStatus: true,
      );
      if (memberIndex >= 0) {
        members[memberIndex] = approved;
      } else {
        members.add(approved);
      }

      return snapshot.copyWith(
        pending: pending,
        members: members,
        pendingCount: snapshot.pendingCount > 0 ? snapshot.pendingCount - 1 : 0,
        activeCount: memberIndex >= 0
            ? snapshot.activeCount
            : snapshot.activeCount + 1,
      );
    },
  );

  Future<bool> reject(String userId) => _mutateMember(
    userId: userId,
    action: 'reject',
    request: () => _reject(MemberIdParams(userId: userId)),
    optimistic: (snapshot) {
      final pending = List<ShopMember>.of(snapshot.pending);
      final index = pending.indexWhere((member) => member.id == userId);
      if (index < 0) return snapshot;

      pending.removeAt(index);
      return snapshot.copyWith(
        pending: pending,
        pendingCount: snapshot.pendingCount > 0 ? snapshot.pendingCount - 1 : 0,
      );
    },
  );

  Future<bool> changeRole(String userId, String role) => _mutateMember(
    userId: userId,
    action: 'role',
    request: () => _update(UpdateMemberParams(userId: userId, role: role)),
    optimistic: (snapshot) => snapshot.copyWith(
      members: [
        for (final member in snapshot.members)
          if (member.id == userId) member.copyWith(role: role) else member,
      ],
    ),
  );

  Future<bool> setActive(String userId, bool active) => _mutateMember(
    userId: userId,
    action: 'toggle',
    request: () =>
        _update(UpdateMemberParams(userId: userId, activeStatus: active)),
    optimistic: (snapshot) => snapshot.copyWith(
      members: [
        for (final member in snapshot.members)
          if (member.id == userId)
            member.copyWith(activeStatus: active)
          else
            member,
      ],
    ),
  );

  Future<bool> remove(String userId) => _mutateMember(
    userId: userId,
    action: 'remove',
    request: () => _remove(MemberIdParams(userId: userId)),
    optimistic: (snapshot) {
      final members = List<ShopMember>.of(snapshot.members);
      final index = members.indexWhere((member) => member.id == userId);
      if (index < 0) return snapshot;

      members.removeAt(index);
      return snapshot.copyWith(
        members: members,
        activeCount: snapshot.activeCount > 0 ? snapshot.activeCount - 1 : 0,
      );
    },
  );

  Future<bool> createRole(String name) =>
      _reloadAfter(() => _createRole(RoleNameParams(name: name)));

  Future<bool> deleteRole(String roleId) =>
      _reloadAfter(() => _deleteRole(RoleIdParams(roleId: roleId)));

  /// Runs one member action and applies its result to the visible lists
  /// immediately. Waiting for a second list fetch made Approve/Remove feel
  /// stuck: the card stayed on screen with no motion until the reload landed.
  Future<bool> _mutateMember({
    required String userId,
    required String action,
    required Future<void> Function() request,
    required TeamSnapshot Function(TeamSnapshot snapshot) optimistic,
  }) async {
    // One mutation at a time. The cards disable their controls from
    // [isMemberBusy], so this is a guard rather than the primary UX.
    if (_busyMemberId != null) return false;

    _busyMemberId = userId;
    _busyAction = action;
    notifyListeners();

    final ok = await runAsync((_) async {
      await request();
      return true;
    }, showLoading: false);

    _busyMemberId = null;
    _busyAction = null;

    if (ok == true && _snapshot != null) {
      _snapshot = optimistic(_snapshot!);
    }

    notifyListeners();
    return ok == true;
  }

  /// Role add/delete still refetches: the server owns the catalogue and a
  /// stale picker would make the next approval fail validation.
  Future<bool> _reloadAfter(Future<void> Function() action) async {
    final ok = await runAsync((_) async {
      await action();
      return true;
    });
    if (ok != true) return false;

    await load();
    return true;
  }
}
