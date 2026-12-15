import '../admin_theme.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/user/user_model.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/common/sponsor_role_mark.dart';
import '../../profile/profile_screen.dart';

const _border = Color(0xFF26354A);

const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

class AdminUsersTab extends StatefulWidget {
  final StaffRole myRole;
  final VoidCallback onUserModified;
  const AdminUsersTab(
      {super.key, required this.myRole, required this.onUserModified});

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
    try {
      switch (action) {
        case 'copy_id':
          await Clipboard.setData(ClipboardData(text: targetUser.id));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('ID de usuario copiado al portapapeles 📋'),
                behavior: SnackBarBehavior.floating));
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
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content:
                    Text('No tienes permisos suficientes para cambiar rangos'),
                backgroundColor: Colors.red));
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
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title:
                  const Text('Eliminar cuenta', style: TextStyle(color: _text)),
              content: Text(
                  '¿Estás seguro de que quieres eliminar permanentemente a @${targetUser.username}?',
                  style: const TextStyle(color: _sub)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar')),
                ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text('Eliminar')),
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
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Text('Forzar cambio de contraseña',
                  style: TextStyle(color: _text)),
              content: Text(
                  '¿Deseas obligar a @${targetUser.username} a cambiar su contraseña en su próximo inicio de sesión?',
                  style: const TextStyle(color: _sub)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar')),
                ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade700),
                    child: const Text('Forzar Cambio')),
              ],
            ),
          );
          if (confirm == true) {
            await ApiService.adminForceUserPasswordReset(targetUser.id);
          }
          break;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Acción aplicada correctamente'),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating));
        await _load(query: _searchCtrl.text);
        widget.onUserModified();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  void _showUserDetails(UserModel user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: _border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.2),
                  backgroundImage: user.avatarUrl.isNotEmpty
                      ? NetworkImage(user.avatarUrl)
                      : null,
                  child: user.avatarUrl.isEmpty
                      ? Text(user.username[0].toUpperCase(),
                          style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 20))
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('@${user.username}',
                          style: const TextStyle(
                              color: _text,
                              fontWeight: FontWeight.w800,
                              fontSize: 16)),
                      Text(user.fullName,
                          style: const TextStyle(color: _sub, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: _border),
            const SizedBox(height: 8),
            _infoRow('UUID', user.id, isCopyable: true),
            _infoRow('Rango Actual', user.staffRole.title),
            if (user.isSponsor) _infoRow('Rol decorativo', 'Patrocinador'),
            _infoRow('Seguidores', '${user.followersCount}'),
            _infoRow('Siguiendo', '${user.followingCount}'),
            _infoRow('Publicaciones', '${user.postsCount}'),
            if (user.createdAt != null)
              _infoRow('Fecha Registro',
                  user.createdAt!.toLocal().toString().substring(0, 10)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: user.id)),
                  );
                },
                icon: const AdaptiveIcon(Icons.person_rounded),
                label: const Text('Ver Perfil Público'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool isCopyable = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: _sub, fontSize: 13)),
          Row(
            children: [
              Text(
                value.length > 20 ? '${value.substring(0, 16)}...' : value,
                style: const TextStyle(
                    color: _text, fontWeight: FontWeight.w700, fontSize: 13),
              ),
              if (isCopyable) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: const AdaptiveIcon(Icons.copy_rounded,
                      size: 14, color: AppTheme.primaryColor),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Copiado al portapapeles'),
                        behavior: SnackBarBehavior.floating));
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
    final list = _filteredUsers;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: TextField(
          controller: _searchCtrl,
          style: const TextStyle(color: _text),
          onChanged: _search,
          decoration: InputDecoration(
            hintText: 'Buscar por username o nombre...',
            hintStyle: const TextStyle(color: _sub),
            prefixIcon: const AdaptiveIcon(Icons.search, color: _sub),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const AdaptiveIcon(Icons.clear, color: _sub, size: 18),
                    onPressed: () {
                      _searchDebounce?.cancel();
                      _searchCtrl.clear();
                      _load(query: '', resetPage: true);
                    })
                : null,
            filled: true,
            fillColor: _surface,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.primaryColor)),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('Todos ($_total)', 'all'),
                    const SizedBox(width: 8),
                    _filterChip('Staff', 'staff'),
                    const SizedBox(width: 8),
                    _filterChip('Baneados', 'banned'),
                    const SizedBox(width: 8),
                    _filterChip('Verificados', 'verified'),
                    const SizedBox(width: 8),
                    _filterChip('Beta', 'beta'),
                  ],
                ),
              ),
            ),
            PopupMenuButton<String>(
              icon: const AdaptiveIcon(Icons.sort_rounded, color: _sub, size: 20),
              color: _surface,
              onSelected: (s) => setState(() => _sort = s),
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'recent',
                    child:
                        Text('Más recientes', style: TextStyle(color: _text))),
                const PopupMenuItem(
                    value: 'followers',
                    child:
                        Text('Más seguidores', style: TextStyle(color: _text))),
                const PopupMenuItem(
                    value: 'alpha',
                    child:
                        Text('Alfabético A-Z', style: TextStyle(color: _text))),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor))
            : RefreshIndicator(
                onRefresh: () => _load(resetPage: true),
                color: AppTheme.primaryColor,
                child: list.isEmpty
                    ? const Center(
                        child: Text('No se encontraron usuarios',
                            style: TextStyle(color: _sub)))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$_total usuarios · $_page / $_totalPages',
                  style: const TextStyle(color: _sub, fontSize: 12)),
              Row(children: [
                IconButton(
                  tooltip: 'Página anterior',
                  onPressed: _page > 1 && !_isLoading
                      ? () {
                          setState(() => _page--);
                          _load();
                        }
                      : null,
                  icon: const AdaptiveIcon(Icons.chevron_left_rounded),
                ),
                IconButton(
                  tooltip: 'Página siguiente',
                  onPressed: _page < _totalPages && !_isLoading
                      ? () {
                          setState(() => _page++);
                          _load();
                        }
                      : null,
                  icon: const AdaptiveIcon(Icons.chevron_right_rounded),
                ),
              ]),
            ],
          ),
        ),
    ]);
  }

  Widget _filterChip(String label, String key) {
    final active = _filter == key;
    return GestureDetector(
      onTap: () {
        setState(() => _filter = key);
        _load(resetPage: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              active ? AppTheme.primaryColor.withValues(alpha: 0.2) : _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? AppTheme.primaryColor : _border),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: active ? AppTheme.primaryColor : _sub,
              fontSize: 12,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final UserModel user;
  final StaffRole myRole;
  final void Function(UserModel, String) onAction;
  final VoidCallback onShowDetails;
  const _UserCard(
      {required this.user,
      required this.myRole,
      required this.onAction,
      required this.onShowDetails});

  @override
  Widget build(BuildContext context) {
    final isBanned =
        user.bannedUntil != null && user.bannedUntil!.isAfter(DateTime.now());
    final userRole = user.staffRole;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isBanned
                ? Colors.orange.withValues(alpha: 0.6)
                : userRole != StaffRole.none
                    ? userRole.color.withValues(alpha: 0.35)
                    : _border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: userRole != StaffRole.none
                ? userRole.color.withValues(alpha: 0.2)
                : AppTheme.primaryColor.withValues(alpha: 0.15),
            backgroundImage:
                user.avatarUrl.isNotEmpty ? NetworkImage(user.avatarUrl) : null,
            child: user.avatarUrl.isEmpty
                ? Text(
                    user.username.isNotEmpty
                        ? user.username[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                        color: userRole != StaffRole.none
                            ? userRole.color
                            : AppTheme.primaryColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 16),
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
                        style: const TextStyle(
                            color: _text,
                            fontWeight: FontWeight.w800,
                            fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user.isVerified) ...[
                      const SizedBox(width: 4),
                      const AdaptiveIcon(Icons.verified,
                          size: 14, color: Color(0xFF007AFF)),
                    ],
                    if (user.isSponsor) ...[
                      const SizedBox(width: 4),
                      const SponsorRoleMark(size: 10),
                    ],
                    if (userRole != StaffRole.none) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: userRole.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: userRole.color.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          userRole.label,
                          style: TextStyle(
                              color: userRole.color,
                              fontSize: 9,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                    if (user.isBetaTester &&
                        userRole != StaffRole.betatester) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF06B6D4).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: const Color(0xFF06B6D4)
                                  .withValues(alpha: 0.4)),
                        ),
                        child: const Text(
                          '🧪 BETA',
                          style: TextStyle(
                              color: Color(0xFF06B6D4),
                              fontSize: 9,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(user.fullName,
                    style: const TextStyle(color: _sub, fontSize: 12)),
                if (isBanned)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '⛔ Baneado hasta: ${user.bannedUntil?.toLocal().toString().substring(0, 16)}',
                      style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const AdaptiveIcon(Icons.info_outline_rounded, color: _sub, size: 20),
            onPressed: onShowDetails,
            tooltip: 'Detalles del usuario',
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          AdminChip(
              label: '📋 Copiar ID',
              color: const Color(0xFF94A3B8),
              onTap: () => onAction(user, 'copy_id')),
          AdminChip(
              label: user.isVerified ? 'Quitar ✓' : 'Verificar ✓',
              color: const Color(0xFF007AFF),
              onTap: () => onAction(user, 'verify')),
          if (isBanned)
            AdminChip(
                label: 'Desbanear',
                color: AppTheme.primaryColor,
                onTap: () => onAction(user, 'unban'))
          else ...[
            AdminChip(
                label: 'Ban 1h',
                color: Colors.orange,
                onTap: () => onAction(user, 'ban1h')),
            AdminChip(
                label: 'Ban 24h',
                color: Colors.deepOrange,
                onTap: () => onAction(user, 'ban24h')),
            AdminChip(
                label: 'Ban 7d',
                color: Colors.red,
                onTap: () => onAction(user, 'ban7d')),
            AdminChip(
                label: 'Ban permanente',
                color: Colors.redAccent,
                onTap: () => onAction(user, 'ban_permanent')),
          ],
          if (myRole.canManageRoles) ...[
            AdminChip(
                label: '👑 Cambiar Rango',
                color: const Color(0xFFFFD700),
                onTap: () => onAction(user, 'change_role')),
            AdminChip(
                label: user.isBetaTester ? '🧪 Quitar Beta' : '🧪 Hacer Beta',
                color: const Color(0xFF06B6D4),
                onTap: () => onAction(user, 'toggle_betatester')),
          ],
          if (myRole.canManageBadges)
            AdminChip(
                label: user.isSponsor
                    ? '🧭 Quitar Patrocinador'
                    : '🧭 Patrocinador',
                color: const Color(0xFF3196F5),
                onTap: () => onAction(user, 'toggle_sponsor')),
          AdminChip(
              label: '🔑 Forzar Clave',
              color: Colors.amberAccent,
              onTap: () => onAction(user, 'force_password_reset')),
          AdminChip(
              label: 'Eliminar cuenta',
              color: Colors.red.shade400,
              onTap: () => onAction(user, 'delete_account')),
        ]),
      ]),
    );
  }
}

class _RolePickerDialog extends StatelessWidget {
  final UserModel currentUser;
  final bool canAssignOwner;
  const _RolePickerDialog(
      {required this.currentUser, required this.canAssignOwner});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text('Cambiar rango de @${currentUser.username}',
          style: const TextStyle(
              color: _text, fontSize: 16, fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _roleTile(context, StaffRole.none, 'Usuario Normal',
              'Sin permisos de staff', Colors.grey),
          _roleTile(context, StaffRole.mod, '🛡️ Moderador',
              'Stats, moderar posts y reportes', const Color(0xFF007AFF)),
          _roleTile(context, StaffRole.admin, '⚡ Administrador',
              'Todo excepto Configuración', const Color(0xFF00C853)),
          _roleTile(context, StaffRole.dev, '💻 Desarrollador',
              'Acceso Total + Configuración', const Color(0xFFA855F7)),
          if (canAssignOwner)
            _roleTile(context, StaffRole.owner, '👑 Owner / CEO',
                'Propietario de la plataforma', const Color(0xFFFFD700)),
        ],
      ),
    );
  }

  Widget _roleTile(BuildContext context, StaffRole role, String title,
      String desc, Color color) {
    final isSelected = currentUser.staffRole == role;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.15)
            : Colors.black.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? color : _border),
      ),
      child: ListTile(
        onTap: () => Navigator.pop(context, role),
        title: Text(title,
            style: TextStyle(
                color: isSelected ? color : _text,
                fontWeight: FontWeight.w700,
                fontSize: 13)),
        subtitle: Text(desc, style: const TextStyle(color: _sub, fontSize: 11)),
        trailing: isSelected
            ? AdaptiveIcon(Icons.check_circle, color: color, size: 20)
            : null,
      ),
    );
  }
}
