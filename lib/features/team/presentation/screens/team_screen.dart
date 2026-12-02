import 'package:flutter/material.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/shared/l10n/app_strings.dart';
import 'package:posfrontend/features/team/domain/entities/shop_member.dart';
import 'package:posfrontend/features/team/domain/usecases/team_usecases.dart';
import 'package:posfrontend/features/team/presentation/viewmodels/team_view_model.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_drawer.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/app_shell.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';

/// Owner/manager screen for deciding who may use the shop.
///
/// Role is chosen at approval time, not at registration: a link request starts
/// as a cashier and the owner promotes it only after recognising the person.
/// The screen mirrors the backend's limits (a manager cannot touch a manager
/// or the owner, and cannot promote to manager) so those actions are not
/// offered, but the server remains the authority.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TeamViewModel _viewModel;
  bool _viewModelInitialized = false;
  int _tab = 0;

  /// Ceiling on the page column, the same 960 the shop form uses. Wider than
  /// the profile page's 800 because each member row carries a role dropdown
  /// and two action buttons, but narrow enough that a row does not become a
  /// full-screen line on a desktop window.
  static const double _contentMaxWidth = 960;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AuthScope is an InheritedWidget, so it cannot be read from initState.
    // Build the owner-scoped view model on the first dependency pass instead;
    // later theme/locale changes do not need a fresh TeamViewModel.
    if (_viewModelInitialized) return;
    _viewModelInitialized = true;
    final user = AuthScope.userOf(context);
    _viewModel = TeamViewModel(
      getMembers: getIt<GetTeamMembersUseCase>(),
      approve: getIt<ApproveMemberUseCase>(),
      reject: getIt<RejectMemberUseCase>(),
      update: getIt<UpdateMemberUseCase>(),
      remove: getIt<RemoveMemberUseCase>(),
      createRole: getIt<CreateShopRoleUseCase>(),
      deleteRole: getIt<DeleteShopRoleUseCase>(),
      isOwner: user?.isOwner ?? false,
    );
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  bool get _canManage => (AuthScope.userOf(context)?.canManageTeam ?? false);

  Future<void> _refresh() => _viewModel.load();

  @override
  Widget build(BuildContext context) {
    return AppShell(
      active: DrawerDestination.setting,
      scaffoldKey: _scaffoldKey,
      backgroundColor: Colors.transparent,
      wrap: (_, shell) => shell,
      body: (context, isWide) => SafeArea(
        child: Column(
          children: [
            AppScreenTopBar(
              title: context.l10n.t('Team & Access'),
              showBackButton: true,
              // Same rule as the other shell screens: the drawer is already
              // visible on wide layouts, but a phone still needs the handle.
              showMenuButton: !isWide,
              onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  final snapshot = _viewModel.snapshot;
                  final pending = snapshot?.pending ?? const <ShopMember>[];
                  final members = snapshot?.members ?? const <ShopMember>[];

                  // Capped and centred like the shop and profile pages. Without
                  // the cap this page is the only settings sub-screen that
                  // stretches its rows across a desktop window, which is what
                  // made it look like it was using the whole screen.
                  //
                  // The cap also replaces the old `RefreshableBody` here: that
                  // widget wraps its child in a `SingleChildScrollView`, and the
                  // `Expanded` list below has no bounded height inside one — a
                  // `Column` with a flex child in a scroll view throws. The list
                  // now owns the scroll, and the tab strip stays pinned above it.
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _contentMaxWidth,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 24 : 14,
                          vertical: isWide ? 24 : 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!_canManage)
                              AppMessageBanner(
                                message: context.l10n.t(
                                  'Only the shop owner or a manager can view this page.',
                                ),
                                kind: AppMessageKind.warning,
                              )
                            else ...[
                              if (_viewModel.hasError)
                                AppMessageBanner(
                                  message: _viewModel.errorMessage!,
                                  kind: AppMessageKind.error,
                                  onAction: _refresh,
                                  actionLabel: AppStrings.of(context).retry,
                                ),
                              _buildTabs(snapshot, isWide: isWide),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: SizedBox(
                                  height: 3,
                                  child: _viewModel.isActing
                                      ? const LinearProgressIndicator(
                                          minHeight: 3,
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Expanded(
                                child: snapshot == null
                                    ? const Center(
                                        child: CircularProgressIndicator(),
                                      )
                                    : RefreshIndicator(
                                        onRefresh: _refresh,
                                        color: context.palette.accentText,
                                        backgroundColor:
                                            context.palette.surface,
                                        child: _tab == 0
                                            ? _list(
                                                pending,
                                                empty: context.l10n.t(
                                                  'No pending requests.',
                                                ),
                                                builder: _pendingCard,
                                              )
                                            : _list(
                                                members,
                                                empty: context.l10n.t(
                                                  'No members yet.',
                                                ),
                                                builder: _memberCard,
                                              ),
                                      ),
                              ),
                            ],
                          ],
                        ),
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

  Widget _buildTabs(TeamSnapshot? snapshot, {required bool isWide}) {
    final p = context.palette;
    final pendingCount = snapshot?.pendingCount ?? 0;
    final activeCount = snapshot?.activeCount ?? 0;
    final tabs = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tabButton(0, 'Pending', pendingCount),
        const SizedBox(width: 8),
        _tabButton(1, 'Members', activeCount),
      ],
    );
    final helper = Text(
      context.l10n.t('Shop access is managed here.'),
      style: TextStyle(
        color: p.textMuted,
        fontSize: AppTypography.labelSmallSize,
      ),
    );

    // The plus is the only way to add a role, so it sits with the tabs where
    // it is reachable from both of them. An icon button keeps the tab strip
    // from overflowing on a phone; the tooltip still names the action.
    final addRole = IconButton.filledTonal(
      onPressed: _viewModel.isLoading ? null : _manageRoles,
      tooltip: context.l10n.t('Add role'),
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.add, size: 20),
    );

    // Keeping the helper on the same row as the tabs overflowed narrow phones.
    // Wide layouts still get the single-row look; phones stack it underneath.
    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: tabs),
              const SizedBox(width: 8),
              addRole,
            ],
          ),
          const SizedBox(height: 8),
          helper,
        ],
      );
    }

    return Row(
      children: [
        tabs,
        const Spacer(),
        helper,
        const SizedBox(width: 8),
        addRole,
      ],
    );
  }

  Widget _tabButton(int index, String label, int count) {
    final p = context.palette;
    final active = _tab == index;

    return InkWell(
      onTap: () => setState(() => _tab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? p.selectionTint : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? p.primary : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.t(label),
              style: TextStyle(
                color: active ? p.primary : p.textSecondary,
                fontSize: AppTypography.bodySmallSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: active ? p.primary : p.chipBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: active ? p.accentText : p.textSecondary,
                  fontSize: AppTypography.labelSmallSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(
    List<ShopMember> members, {
    required String empty,
    required Widget Function(ShopMember) builder,
  }) {
    if (members.isEmpty) {
      // A list rather than a bare `Center` so the empty state is still
      // draggable for pull-to-refresh; the viewport-tall box keeps it
      // vertically centred instead of hugging the tab strip.
      return LayoutBuilder(
        builder: (context, constraints) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: constraints.maxHeight,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 48,
                        color: context.palette.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        empty,
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: AppTypography.bodyMediumSize,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: members.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => builder(members[index]),
    );
  }

  Widget _pendingCard(ShopMember member) {
    final p = context.palette;
    String role = 'cashier';

    return StatefulBuilder(
      builder: (context, setCardState) {
        final choices = _roleChoices(current: role);
        // A manager cannot promote anybody to manager, so the owner-only
        // option is filtered out of their list instead of failing on submit.
        if (!choices.any((item) => item.name == role) && choices.isNotEmpty) {
          role = choices.first.name;
        }

        final busy = _viewModel.isMemberBusy(member.id);
        final approving = _viewModel.isMemberActionLoading(
          member.id,
          'approve',
        );
        final rejecting = _viewModel.isMemberActionLoading(member.id, 'reject');
        final disabled = busy || _viewModel.isLoading;

        return _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _identity(member),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    context.l10n.t('Approve as'),
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppTypography.bodySmallSize,
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: role,
                    items: [
                      for (final item in choices)
                        DropdownMenuItem<String>(
                          value: item.name,
                          child: Text(item.displayLabel),
                        ),
                    ],
                    onChanged: disabled
                        ? null
                        : (value) => setCardState(
                            () => role = value ?? choices.first.name,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: disabled ? null : () => _approve(member, role),
                      icon: approving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(context.l10n.t('Approve')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: disabled ? null : () => _reject(member),
                      icon: rejecting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.primary,
                              ),
                            )
                          : const Icon(Icons.close, size: 18),
                      label: Text(context.l10n.t('Decline')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _memberCard(ShopMember member) {
    final p = context.palette;
    final editable = member.isEditableBy(_viewModel.isOwner);
    final memberRole = member.role.trim().toLowerCase();
    final choices = _roleChoices(
      current: memberRole.isEmpty ? null : memberRole,
    );
    final role = choices.any((item) => item.name == memberRole)
        ? memberRole
        : (choices.isEmpty ? 'cashier' : choices.first.name);

    final busy = _viewModel.isMemberBusy(member.id);
    final roleSaving = _viewModel.isMemberActionLoading(member.id, 'role');
    final toggling = _viewModel.isMemberActionLoading(member.id, 'toggle');
    final removing = _viewModel.isMemberActionLoading(member.id, 'remove');
    final disabled = !editable || busy || _viewModel.isLoading;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _identity(member)),
              const SizedBox(width: 8),
              _chip(
                member.activeStatus
                    ? context.l10n.t('Active')
                    : context.l10n.t('Disabled'),
                active: member.activeStatus,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                context.l10n.t('Role'),
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppTypography.bodySmallSize,
                ),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: role,
                items: [
                  for (final item in choices)
                    DropdownMenuItem<String>(
                      value: item.name,
                      child: Text(item.displayLabel),
                    ),
                ],
                onChanged: disabled
                    ? null
                    : (value) {
                        if (value != null && value != role) {
                          _changeRole(member, value);
                        }
                      },
              ),
              if (roleSaving) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.accentText,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: disabled
                    ? null
                    : () => _setActive(member, !member.activeStatus),
                icon: toggling
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.accentText,
                        ),
                      )
                    : Icon(
                        member.activeStatus
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                        size: 18,
                      ),
                label: Text(
                  member.activeStatus
                      ? context.l10n.t('Disable')
                      : context.l10n.t('Enable'),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: disabled ? null : () => _remove(member),
                icon: removing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.red,
                        ),
                      )
                    : const Icon(Icons.delete_outline, size: 18),
                label: Text(context.l10n.t('Remove')),
                style: TextButton.styleFrom(foregroundColor: AppColors.red),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _identity(ShopMember member) {
    final p = context.palette;
    final initial = member.fullName.trim().isEmpty
        ? '?'
        : member.fullName.trim()[0].toUpperCase();

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.selectionTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              initial,
              style: TextStyle(
                color: p.primary,
                fontWeight: FontWeight.w700,
                fontSize: AppTypography.bodyMediumSize,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: AppTypography.bodyMediumSize,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                member.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppTypography.labelSmallSize,
                ),
              ),
              if (member.joinedAt != null) ...[
                const SizedBox(height: 2),
                Text(
                  '${context.l10n.t('Joined')}: ${member.joinedAt!.toLocal().toString().split(' ').first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: AppTypography.labelSmallSize,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, {required bool active}) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: active ? p.successBg : p.warningBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? p.successFg : p.warningFg,
          fontSize: AppTypography.labelSmallSize,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.cardShadow,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  /// Roles to show in a picker, filtered by what this actor may assign.
  ///
  /// A manager cannot assign the manager role. If a member already holds a role
  /// missing from the catalogue (the owner row, or a role an older server did
  /// not send), it is added as a synthetic entry so DropdownButton's value
  /// still matches exactly one item.
  List<ShopRole> _roleChoices({String? current}) {
    final normalizedCurrent = (current ?? '').trim().toLowerCase();
    final choices = <ShopRole>[];
    for (final role in _viewModel.roles) {
      if (role.isManager &&
          !_viewModel.isOwner &&
          role.name != normalizedCurrent) {
        continue;
      }
      choices.add(role);
    }
    if (normalizedCurrent.isNotEmpty &&
        !choices.any((role) => role.name == normalizedCurrent)) {
      choices.add(
        ShopRole(
          id: normalizedCurrent,
          name: normalizedCurrent,
          label: _roleLabel(normalizedCurrent),
        ),
      );
    }
    return choices;
  }

  String _roleLabel(String role) {
    if (role.isEmpty) return 'Cashier';
    return role[0].toUpperCase() + role.substring(1);
  }

  Future<void> _manageRoles() {
    return showDialog<void>(
      context: context,
      builder: (_) => _RoleManagerDialog(viewModel: _viewModel),
    );
  }

  Future<void> _approve(ShopMember member, String role) async {
    final ok = await _viewModel.approve(member.id, role);
    if (!mounted) return;
    if (ok) {
      showSuccessSnackBar(context, '${member.fullName} approved.');
    } else if (_viewModel.hasError) {
      showErrorSnackBar(context, _viewModel.errorMessage!);
    }
  }

  Future<void> _reject(ShopMember member) async {
    final confirmed = await _confirm(
      'Decline request?',
      '${member.fullName} will not be able to sign in to this shop.',
    );
    if (!confirmed || !mounted) return;

    final ok = await _viewModel.reject(member.id);
    if (!mounted) return;
    if (ok) {
      showSuccessSnackBar(context, 'Request declined.');
    } else if (_viewModel.hasError) {
      showErrorSnackBar(context, _viewModel.errorMessage!);
    }
  }

  Future<void> _changeRole(ShopMember member, String role) async {
    final ok = await _viewModel.changeRole(member.id, role);
    if (!mounted) return;
    if (ok) {
      showSuccessSnackBar(context, 'Role updated.');
    } else if (_viewModel.hasError) {
      showErrorSnackBar(context, _viewModel.errorMessage!);
    }
  }

  Future<void> _setActive(ShopMember member, bool active) async {
    final ok = await _viewModel.setActive(member.id, active);
    if (!mounted) return;
    if (ok) {
      showSuccessSnackBar(
        context,
        active ? 'Member enabled.' : 'Member disabled.',
      );
    } else if (_viewModel.hasError) {
      showErrorSnackBar(context, _viewModel.errorMessage!);
    }
  }

  Future<void> _remove(ShopMember member) async {
    final confirmed = await _confirm(
      'Remove member?',
      '${member.fullName} will lose access. Their sales history is kept.',
    );
    if (!confirmed || !mounted) return;

    final ok = await _viewModel.remove(member.id);
    if (!mounted) return;
    if (ok) {
      showSuccessSnackBar(context, 'Member removed.');
    } else if (_viewModel.hasError) {
      showErrorSnackBar(context, _viewModel.errorMessage!);
    }
  }

  Future<bool> _confirm(String title, String body) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(context.l10n.t(title)),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(context.l10n.t('Cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.red),
                child: Text(context.l10n.t('Confirm')),
              ),
            ],
          ),
        ) ??
        false;
  }
}

/// Add or remove this shop's own roles.
///
/// Built in roles are listed but cannot be removed: the backend keys approval
/// authority off `owner` and `manager`. Custom roles are labels for members and
/// never grant access to this screen.
class _RoleManagerDialog extends StatefulWidget {
  final TeamViewModel viewModel;

  const _RoleManagerDialog({required this.viewModel});

  @override
  State<_RoleManagerDialog> createState() => _RoleManagerDialogState();
}

class _RoleManagerDialogState extends State<_RoleManagerDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a role name.');
      return;
    }

    final normalized = name.toLowerCase();
    final duplicate = widget.viewModel.roles.any(
      (role) =>
          role.name.toLowerCase() == normalized ||
          role.displayLabel.toLowerCase() == normalized,
    );
    if (duplicate) {
      setState(() => _error = 'This role already exists.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final ok = await widget.viewModel.createRole(name);
    if (!mounted) return;

    setState(() {
      _saving = false;
      if (ok) {
        _controller.clear();
        _error = null;
      } else {
        _error = widget.viewModel.errorMessage ?? 'Could not add the role.';
      }
    });
  }

  Future<void> _delete(ShopRole role) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.t('Delete role?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              role.displayLabel,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.t(
                'Members already using this role must be moved before it can '
                'be deleted.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: Text(context.l10n.t('Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final ok = await widget.viewModel.deleteRole(role.id);
    if (!mounted) return;

    setState(() {
      _saving = false;
      if (!ok) {
        _error = widget.viewModel.errorMessage ?? 'Could not delete the role.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final roles = widget.viewModel.roles;
        final busy = _saving || widget.viewModel.isLoading;

        return AlertDialog(
          title: Text(context.l10n.t('Roles')),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.l10n.t(
                    'Custom roles are labels for members. Only the owner and '
                    'managers can approve people.',
                  ),
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: AppTypography.labelSmallSize,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: roles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, index) {
                      final role = roles[index];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        title: Text(role.displayLabel),
                        subtitle: role.builtIn
                            ? null
                            : Text(
                                role.name,
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: AppTypography.labelSmallSize,
                                ),
                              ),
                        trailing: role.builtIn
                            ? Text(
                                context.l10n.t('Built-in'),
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: AppTypography.labelSmallSize,
                                ),
                              )
                            : IconButton(
                                tooltip: context.l10n.t('Delete role'),
                                onPressed: busy ? null : () => _delete(role),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                color: AppColors.red,
                                visualDensity: VisualDensity.compact,
                              ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: AppColors.red,
                      fontSize: AppTypography.labelSmallSize,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: _controller,
                  enabled: !busy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    labelText: context.l10n.t('New role name'),
                    hintText: context.l10n.t('e.g. Stock Keeper'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: busy ? null : _add,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add, size: 18),
                    label: Text(context.l10n.t('Add Role')),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.t('Close')),
            ),
          ],
        );
      },
    );
  }
}
