import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:kirux/src/widgets/common/kirux_options_sheet.dart';
import '../../../models/user/user_model.dart';
import '../../../services/api/api_service.dart';
import '../../../widgets/common/sponsor_role_mark.dart';
import '../../profile/profile_screen.dart';
import '../admin_theme.dart';

class AdminUsersTab extends StatefulWidget {
  final StaffRole myRole;
  final VoidCallback onUserModified;
  const AdminUsersTab({
    super.key,
    required this.myRole,
    required this.onUserModified,
  });

  @override
  State<AdminUsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<AdminUsersTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<UserModel> _users = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  String _filter = 'all';
  String _sort = 'recent';
  int _page = 1;
  int _total = 0;
  int _totalPages = 1;
  static const int _pageSize = 25;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _load(query: query, resetPage: true);
    });
  }

  Future<void> _load({String? query, bool resetPage = false}) async {
    if (resetPage) _page = 1;
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.getAdminUsersPage(
        query: query ?? _searchCtrl.text,
        status: _filter,
        page: _page,
        limit: _pageSize,
      );
      if (mounted) {
        setState(() {
          _users = List<UserModel>.from(result['users'] as List);
          _total = result['total'] as int? ?? _users.length;
          _totalPages = result['totalPages'] as int? ?? 1;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar los usuarios: $error'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  List<UserModel> get _filteredUsers {
    final res = List<UserModel>.from(_users);

    if (_sort == 'followers') {
      res.sort((a, b) => b.followersCount.compareTo(a.followersCount));
    } else if (_sort == 'alpha') {
      res.sort((a, b) =>
          a.username.toLowerCase().compareTo(b.username.toLowerCase()));
    }
    return res;
  }

  Future<void> _action(UserModel targetUser, String action) async {
    final p = AdminPalette.of(context);
    try {
      switch (action) {
        case 'copy_id':
          await Clipboard.setData(ClipboardData(text: targetUser.id));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('ID de usuario copiado al portapapeles'),
              behavior: SnackBarBehavior.floating,
            ));
          }
          return;
        case 'ban1h':
          await ApiService.adminBanUser(targetUser.id, hours: 1);
          break;
        case 'ban24h':
          await ApiService.adminBanUser(targetUser.id, hours: 24);
          break;
        case 'ban7d':
          await ApiService.adminBanUser(targetUser.id, hours: 168);
          break;
        case 'ban_permanent':
          await ApiService.adminBanUser(targetUser.id, hours: 999999);
          break;
        case 'unban':
          await ApiService.adminUnbanUser(targetUser.id);
          break;
        case 'verify':
          await ApiService.adminVerifyUser(targetUser.id,
              value: !targetUser.isVerified);
          break;
        case 'change_role':
          if (!widget.myRole.canManageRoles) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: const Text(
                  'No tienes permisos suficientes para cambiar rangos'),
              backgroundColor: p.error,
            ));
            return;
          }
          final newRole = await showDialog<StaffRole>(
            context: context,
            builder: (ctx) => _RolePickerDialog(
              currentUser: targetUser,
              canAssignOwner: widget.myRole == StaffRole.owner,
            ),
          );
          if (newRole != null) {
            await ApiService.adminSetStaffRole(targetUser.id, newRole);
          }
          break;
        case 'toggle_betatester':
          await ApiService.adminToggleBetatester(targetUser.id,
              targetUsername: targetUser.username);
          break;
        case 'toggle_sponsor':
          await ApiService.adminToggleSponsor(targetUser.id,
              targetUsername: targetUser.username);
          break;
        case 'delete_account':
          final confirm = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: p.surface,
              surfaceTintColor: Colors.transparent,
              shape: adminDialogShape(p),
              title: Text(
                'Eliminar cuenta',
                style: TextStyle(
                    color: p.text, fontWeight: FontWeight.w700, fontSize: 16),
              ),
              content: Text(
                '¿Estás seguro de que quieres eliminar permanentemente a @${targetUser.username}?',
                style: TextStyle(color: p.subtext, fontSize: 13.5),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('Cancelar', style: TextStyle(color: p.subtext)),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.error,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Eliminar'),
                ),
              ],
            ),
          );
          if (confirm == true) {
            await ApiService.adminDeleteUser(targetUser.id);
          }
          break;
        case 'force_password_reset':
          final confirm = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: p.surface,
              surfaceTintColor: Colors.transparent,
              shape: adminDialogShape(p),
              title: Text(
                'Forzar cambio de contraseña',
                style: TextStyle(
                    color: p.text, fontWeight: FontWeight.w700, fontSize: 16),
              ),
              content: Text(
                '¿Deseas obligar a @${targetUser.username} a cambiar su contraseña en su próximo inicio de sesión?',
                style: TextStyle(color: p.subtext, fontSize: 13.5),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('Cancelar', style: TextStyle(color: p.subtext)),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.warning,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Forzar cambio'),
                ),
              ],
            ),
          );
          if (confirm == true) {
            await ApiService.adminForceUserPasswordReset(targetUser.id);
          }
          break;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Acción aplicada correctamente'),
          backgroundColor: p.accent,
          behavior: SnackBarBehavior.floating,
        ));
        await _load(query: _searchCtrl.text);
        widget.onUserModified();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  void _showUserDetails(UserModel user) {
    final p = AdminPalette.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSheetHeader(
              title: '@${user.username}',
              subtitle: user.fullName,
              leading: CircleAvatar(
                radius: 22,
                backgroundColor: p.accent.withValues(alpha: 0.14),
                backgroundImage: user.avatarUrl.isNotEmpty
                    ? NetworkImage(user.avatarUrl)
                    : null,
                child: user.avatarUrl.isEmpty
                    ? Text(
                        user.username.isNotEmpty
                            ? user.username[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: p.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: p.divider, height: 1),
            const SizedBox(height: 10),
            _infoRow(p, 'UUID', user.id, isCopyable: true),
            _infoRow(p, 'Rango actual', user.staffRole.title),
            if (user.isSponsor) _infoRow(p, 'Rol decorativo', 'Patrocinador'),
            _infoRow(p, 'Seguidores', '${user.followersCount}'),
            _infoRow(p, 'Siguiendo', '${user.followingCount}'),
            _infoRow(p, 'Publicaciones', '${user.postsCount}'),
            if (user.createdAt != null)
              _infoRow(p, 'Fecha registro',
                  user.createdAt!.toLocal().toString().substring(0, 10)),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: user.id)),
                  );
                },
                icon: const AdaptiveIcon(Icons.person_rounded, size: 18),
                label: const Text('Ver perfil público'),
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(AdminPalette p, String label, String value,
      {bool isCopyable = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: p.subtext, fontSize: 13)),
          Row(
            children: [
              Text(
                value.length > 20 ? '${value.substring(0, 16)}...' : value,
                style: TextStyle(
                  color: p.text,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (isCopyable) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: AdaptiveIcon(Icons.copy_rounded,
                      size: 14, color: p.accent),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Copiado al portapapeles'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);
    final list = _filteredUsers;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar por username o nombre...',
            onChanged: _search,
            onClear: () {
              _searchDebounce?.cancel();
              _searchCtrl.clear();
              _load(query: '', resetPage: true);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('Todos ($_total)', 'all'),
                      const SizedBox(width: 6),
                      _filterChip('Staff', 'staff'),
                      const SizedBox(width: 6),
                      _filterChip('Baneados', 'banned'),
                      const SizedBox(width: 6),
                      _filterChip('Verificados', 'verified'),
                      const SizedBox(width: 6),
                      _filterChip('Beta', 'beta'),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Ordenar',
                icon: AdaptiveIcon(Icons.sort_rounded,
                    color: p.subtext, size: 20),
                onPressed: () async {
                  final s = await showKiruxOptionsSheet<String>(
                    context,
                    title: 'Ordenar usuarios',
                    options: [
                      KiruxSheetOption<String>(
                        value: 'recent',
                        label: 'Más recientes',
                        icon: Icons.schedule_rounded,
                        selected: _sort == 'recent',
                      ),
                      KiruxSheetOption<String>(
                        value: 'followers',
                        label: 'Más seguidores',
                        icon: Icons.people_rounded,
                        selected: _sort == 'followers',
                      ),
                      KiruxSheetOption<String>(
                        value: 'alpha',
                        label: 'Alfabético A-Z',
                        icon: Icons.sort_by_alpha_rounded,
                        selected: _sort == 'alpha',
                      ),
                    ],
                  );
                  if (mounted && s != null) setState(() => _sort = s);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: p.accent))
              : RefreshIndicator(
                  onRefresh: () => _load(resetPage: true),
                  color: p.accent,
                  child: list.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 60),
                            AdminEmptyState(
                              icon: Icons.people_outline_rounded,
                              title: 'No se encontraron usuarios',
                              subtitle:
                                  'Prueba ajustando el término de búsqueda o filtro.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                          itemCount: list.length,
                          itemBuilder: (_, i) => _UserCard(
                            user: list[i],
                            myRole: widget.myRole,
                            onAction: _action,
                            onShowDetails: () => _showUserDetails(list[i]),
                          ),
                        ),
                ),
        ),
        if (_totalPages > 1)
          AdminPaginationBar(
            label: '$_total usuarios · pág $_page / $_totalPages',
            page: _page,
            totalPages: _totalPages,
            isLoading: _isLoading,
            onPrev: () {
              setState(() => _page--);
              _load();
            },
            onNext: () {
              setState(() => _page++);
              _load();
            },
          ),
      ],
    );
  }

  Widget _filterChip(String label, String key) {
    return AdminFilterPill(
      label: label,
      active: _filter == key,
      onTap: () {
        setState(() => _filter = key);
        _load(resetPage: true);
      },
    );
  }
}

class _UserCard extends StatelessWidget {
  final UserModel user;
  final StaffRole myRole;
  final void Function(UserModel, String) onAction;
  final VoidCallback onShowDetails;

  const _UserCard({
    required this.user,
    required this.myRole,
    required this.onAction,
    required this.onShowDetails,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final isBanned =
        user.bannedUntil != null && user.bannedUntil!.isAfter(DateTime.now());
    final userRole = user.staffRole;

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      borderColor: isBanned ? p.warning.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: userRole != StaffRole.none
                    ? userRole.color.withValues(alpha: 0.14)
                    : p.surfaceSubtle,
                backgroundImage: user.avatarUrl.isNotEmpty
                    ? NetworkImage(user.avatarUrl)
                    : null,
                child: user.avatarUrl.isEmpty
                    ? Text(
                        user.username.isNotEmpty
                            ? user.username[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: userRole != StaffRole.none
                              ? userRole.color
                              : p.subtext,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '@${user.username}',
                            style: TextStyle(
                              color: p.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              letterSpacing: -0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (user.isVerified) ...[
                          const SizedBox(width: 4),
                          AdaptiveIcon(Icons.verified,
                              size: 14, color: p.info),
                        ],
                        if (user.isSponsor) ...[
                          const SizedBox(width: 4),
                          const SponsorRoleMark(size: 10),
                        ],
                        if (userRole != StaffRole.none) ...[
                          const SizedBox(width: 6),
                          AdminStatusPill(
                            label: userRole.label,
                            color: userRole.color,
                          ),
                        ],
                        if (user.isBetaTester &&
                            userRole != StaffRole.betatester) ...[
                          const SizedBox(width: 6),
                          AdminStatusPill(label: 'BETA', color: p.info),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.subtext, fontSize: 12),
                    ),
                    if (isBanned) ...[
                      const SizedBox(height: 5),
                      AdminStatusPill(
                        label:
                            'Baneado hasta ${user.bannedUntil?.toLocal().toString().substring(0, 16)}',
                        color: p.warning,
                        icon: Icons.block_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: AdaptiveIcon(Icons.info_outline_rounded,
                    color: p.subtext, size: 19),
                onPressed: onShowDetails,
                tooltip: 'Detalles del usuario',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AdminChip(
                label: 'Copiar ID',
                icon: Icons.copy_rounded,
                color: p.subtext,
                onTap: () => onAction(user, 'copy_id'),
              ),
              AdminChip(
                label: user.isVerified ? 'Quitar verif.' : 'Verificar',
                icon: Icons.verified_outlined,
                color: p.info,
                onTap: () => onAction(user, 'verify'),
              ),
              if (isBanned)
                AdminChip(
                  label: 'Desbanear',
                  icon: Icons.lock_open_rounded,
                  color: p.success,
                  onTap: () => onAction(user, 'unban'),
                )
              else ...[
                AdminChip(
                  label: 'Ban 1h',
                  color: p.warning,
                  onTap: () => onAction(user, 'ban1h'),
                ),
                AdminChip(
                  label: 'Ban 24h',
                  color: Colors.deepOrange,
                  onTap: () => onAction(user, 'ban24h'),
                ),
                AdminChip(
                  label: 'Ban 7d',
                  color: p.error,
                  onTap: () => onAction(user, 'ban7d'),
                ),
                AdminChip(
                  label: 'Ban perm.',
                  color: p.error,
                  onTap: () => onAction(user, 'ban_permanent'),
                ),
              ],
              if (myRole.canManageRoles) ...[
                AdminChip(
                  label: 'Rango',
                  icon: Icons.military_tech_rounded,
                  color: p.purple,
                  onTap: () => onAction(user, 'change_role'),
                ),
                AdminChip(
                  label: user.isBetaTester ? 'Quitar Beta' : 'Hacer Beta',
                  color: p.info,
                  onTap: () => onAction(user, 'toggle_betatester'),
                ),
              ],
              if (myRole.canManageBadges)
                AdminChip(
                  label: user.isSponsor
                      ? 'Quitar Patrocinador'
                      : 'Patrocinador',
                  color: const Color(0xFF3196F5),
                  onTap: () => onAction(user, 'toggle_sponsor'),
                ),
              AdminChip(
                label: 'Forzar clave',
                icon: Icons.key_rounded,
                color: p.warning,
                onTap: () => onAction(user, 'force_password_reset'),
              ),
              AdminChip(
                label: 'Eliminar',
                icon: Icons.delete_outline_rounded,
                color: p.error,
                onTap: () => onAction(user, 'delete_account'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RolePickerDialog extends StatelessWidget {
  final UserModel currentUser;
  final bool canAssignOwner;

  const _RolePickerDialog({
    required this.currentUser,
    required this.canAssignOwner,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: adminDialogShape(p),
      title: Text(
        'Cambiar rango de @${currentUser.username}',
        style: TextStyle(
          color: p.text,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _roleTile(context, p, StaffRole.none, 'Usuario normal',
              'Sin permisos de staff', p.subtext),
          _roleTile(context, p, StaffRole.mod, 'Moderador',
              'Stats, moderar posts y reportes', p.info),
          _roleTile(context, p, StaffRole.admin, 'Administrador',
              'Todo excepto configuración', p.success),
          _roleTile(context, p, StaffRole.dev, 'Desarrollador',
              'Acceso total + configuración', p.purple),
          if (canAssignOwner)
            _roleTile(context, p, StaffRole.owner, 'Owner / CEO',
                'Propietario de la plataforma', p.warning),
        ],
      ),
    );
  }

  Widget _roleTile(BuildContext context, AdminPalette p, StaffRole role,
      String title, String desc, Color color) {
    final isSelected = currentUser.staffRole == role;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.12)
            : p.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? color.withValues(alpha: 0.6) : p.border,
        ),
      ),
      child: ListTile(
        dense: true,
        onTap: () => Navigator.pop(context, role),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? color : p.text,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
        subtitle: Text(desc, style: TextStyle(color: p.subtext, fontSize: 11.5)),
        trailing: isSelected
            ? AdaptiveIcon(Icons.check_circle_rounded, color: color, size: 19)
            : null,
      ),
    );
  }
}
