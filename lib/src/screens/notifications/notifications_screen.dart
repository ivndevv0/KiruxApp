import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/system/update_service.dart';
import '../../models/notifications/notification_model.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart' show CommentsSheet;
import '../profile/profile_screen.dart';
import '../chat/dms_screen.dart';
import '../system/maintenance_screen.dart';
import '../../services/system/app_refresh_service.dart';
import '../../widgets/common/liquid_glass.dart';
import '../../widgets/common/user_avatar.dart';

class NotificationBadge extends StatefulWidget {
  final Widget child;
  const NotificationBadge({super.key, required this.child});
  @override
  State<NotificationBadge> createState() => _NotificationBadgeState();
}

class _NotificationBadgeState extends State<NotificationBadge> {
  int _unread = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadCount();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _loadCount();
    });
    AppRefreshService.instance.registerListener('notif_badge', () async {
      if (mounted) await _loadCount();
    });
  }

  @override
  void dispose() {
    AppRefreshService.instance.unregisterListener('notif_badge');
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadCount() async {
    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) return;
      final count = await ApiService.getUnreadNotificationCount();
      if (mounted) setState(() => _unread = count);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned(
          top: -4,
          right: -4,
          child: AnimatedScale(
            scale: _unread > 0 ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.elasticOut,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Text(
                  _unread > 99 ? '99+' : '$_unread',
                  key: ValueKey<int>(_unread),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  List<NotificationModel> _notifs = [];
  List<Map<String, dynamic>> _followRequests = [];
  bool _isLoading = true;
  late TabController _tabCtrl;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _load(showLoading: false);
    });
    AppRefreshService.instance.registerListener('notifs_screen', () async {
      if (mounted) await _load(showLoading: false);
    });
  }

  @override
  void dispose() {
    AppRefreshService.instance.unregisterListener('notifs_screen');
    _tabCtrl.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool showLoading = true}) async {
    if (!mounted) return;
    if (showLoading) setState(() => _isLoading = true);
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final userId = auth.user?['id']?.toString();
      if (userId == null) return;
      final results = await Future.wait<dynamic>([
        ApiService.getNotifications(userId),
        ApiService.getFollowRequests(),
      ]);
      final data = results[0] as List<NotificationModel>;
      final reqs = results[1] as List<Map<String, dynamic>>;
      if (mounted) {
        setState(() {
          _notifs = List<NotificationModel>.of(data);
          _followRequests = reqs;
        });
      }

      await ApiService.markAllNotificationsAsRead(userId);
    } catch (e) {
      debugPrint('Notifications error: $e');
      if (mounted && showLoading) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar las notificaciones: $e'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted && showLoading) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteNotif(NotificationModel notif) async {
    final index = _notifs.indexWhere((item) => item.id == notif.id);
    if (index < 0) return;
    setState(() {
      _notifs.removeWhere((n) => n.id == notif.id);
    });
    try {
      await ApiService.deleteNotification(notif.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!_notifs.any((item) => item.id == notif.id)) {
          _notifs.insert(
              index < _notifs.length ? index : _notifs.length, notif);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo eliminar la notificación: $e'),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  List<NotificationModel> _filtered(String tab) {
    switch (tab) {
      case 'todos':
        return _notifs;
      case 'social':
        return _notifs
            .where((n) => [
                  'like',
                  'comment',
                  'reply',
                  'mention',
                  'mention_comment',
                  'follow',
                  'repost',
                  'new_post',
                  'post'
                ].contains(n.type))
            .toList();
      case 'messages':
        return _notifs
            .where((n) => ['dm', 'dm_accepted', 'message'].contains(n.type))
            .toList();
      case 'system':
        return _notifs.where((n) => n.isSystemNotification).toList();
      default:
        return _notifs;
    }
  }

  Future<void> _acceptFollowRequest(String requesterId) async {
    try {
      await ApiService.acceptFollowRequest(requesterId);
      if (mounted) {
        setState(() {
          _followRequests
              .removeWhere((r) => r['requester_id']?.toString() == requesterId);
          _notifs.removeWhere(
              (n) => n.type == 'follow_request' && n.actorId == requesterId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solicitud aceptada'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo aceptar: $e'),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _rejectFollowRequest(String requesterId) async {
    try {
      await ApiService.rejectFollowRequest(requesterId);
      if (mounted) {
        setState(() {
          _followRequests
              .removeWhere((r) => r['requester_id']?.toString() == requesterId);
          _notifs.removeWhere(
              (n) => n.type == 'follow_request' && n.actorId == requesterId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solicitud rechazada'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo rechazar: $e'),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bg = colors.bg;
    final cardBg = colors.surface;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: colors.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Centro de Notificaciones',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
            color: colors.text,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar actualizaciones',
            icon: const AdaptiveIcon(Icons.system_update_rounded,
                color: AppTheme.primaryColor),
            onPressed: () => UpdateService.showVersionBottomSheet(context),
          ),
          IconButton(
            tooltip: 'Refrescar',
            icon: AdaptiveIcon(Icons.refresh_rounded, color: colors.subtext),
            onPressed: _load,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: LiquidGlassSurface(
              borderRadius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TabBar(
                controller: _tabCtrl,
                isScrollable: true,
                labelColor: colors.primary,
                unselectedLabelColor: colors.subtext,
                indicatorColor: colors.primary,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                tabs: [
            _TabBadge(label: 'Todos', count: _filtered('todos').length),
            _TabBadge(label: 'Social', count: _filtered('social').length),
            _TabBadge(label: 'Mensajes', count: _filtered('messages').length),
                  _TabBadge(
                      label: 'Sistema', count: _filtered('system').length),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: colors.primary))
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _NotifList(
                  notifs: _filtered('todos'),
                  followRequests: _followRequests,
                  onAcceptRequest: _acceptFollowRequest,
                  onRejectRequest: _rejectFollowRequest,
                  emptyMsg: 'No tienes notificaciones aún',
                  emptyIcon: Icons.notifications_none_rounded,
                  onDelete: _deleteNotif,
                  onRefresh: () => _load(showLoading: false),
                ),
                _NotifList(
                  notifs: _filtered('social'),
                  followRequests: _followRequests,
                  onAcceptRequest: _acceptFollowRequest,
                  onRejectRequest: _rejectFollowRequest,
                  emptyMsg: 'Sin actividad social reciente',
                  emptyIcon: Icons.people_outline_rounded,
                  onDelete: _deleteNotif,
                  onRefresh: () => _load(showLoading: false),
                ),
                _NotifList(
                  notifs: _filtered('messages'),
                  emptyMsg: 'Sin mensajes ni solicitudes',
                  emptyIcon: Icons.chat_bubble_outline_rounded,
                  onDelete: _deleteNotif,
                  onRefresh: () => _load(showLoading: false),
                ),
                _NotifList(
                  notifs: _filtered('system'),
                  emptyMsg: 'Sin avisos del sistema ni actualizaciones',
                  emptyIcon: Icons.info_outline_rounded,
                  onDelete: _deleteNotif,
                  onRefresh: () => _load(showLoading: false),
                ),
              ],
            ),
    );
  }
}

class _TabBadge extends StatelessWidget {
  final String label;
  final int count;
  const _TabBadge({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if (count > 0) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: colors.primary.withValues(alpha: 0.3)),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotifList extends StatelessWidget {
  final List<NotificationModel> notifs;
  final List<Map<String, dynamic>> followRequests;
  final Future<void> Function(String requesterId)? onAcceptRequest;
  final Future<void> Function(String requesterId)? onRejectRequest;
  final String emptyMsg;
  final IconData emptyIcon;
  final Function(NotificationModel) onDelete;
  final Future<void> Function() onRefresh;

  const _NotifList({
    required this.notifs,
    this.followRequests = const [],
    this.onAcceptRequest,
    this.onRejectRequest,
    required this.emptyMsg,
    required this.emptyIcon,
    required this.onDelete,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (notifs.isEmpty && followRequests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: colors.card,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
              ),
              child: AdaptiveIcon(emptyIcon,
                  size: 34, color: colors.subtext.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              emptyMsg,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: colors.text),
            ),
            const SizedBox(height: 6),
            Text(
              'Te notificaremos en cuanto ocurra algo relevante',
              style: TextStyle(color: colors.subtext, fontSize: 13),
            ),
          ],
        ),
      );
    }
    final reqCount = followRequests.length;
    final hasReqHeader = reqCount > 0;
    final totalItems = (hasReqHeader ? 1 + reqCount : 0) + notifs.length;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: colors.primary,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: totalItems,
        separatorBuilder: (_, __) => Divider(
          height: 1,
          indent: 76,
          endIndent: 16,
          color: colors.divider,
        ),
        itemBuilder: (_, i) {
          if (hasReqHeader && i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Text(
                'Solicitudes de seguimiento ($reqCount)',
                style: TextStyle(
                  color: colors.subtext,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          }
          if (hasReqHeader && i <= reqCount) {
            final req = followRequests[i - 1];
            final rid = req['requester_id']?.toString() ?? '';
            final username = req['username']?.toString() ?? 'usuario';
            final fullName = req['full_name']?.toString() ?? username;
            final avatar = req['avatar_url']?.toString() ?? '';
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: rid),
                      ),
                    ),
                    child: UserAvatar(
                      avatarUrl: avatar,
                      username: username,
                      radius: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProfileScreen(userId: rid),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '@$username · Quiere seguirte',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => onAcceptRequest?.call(rid),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Aceptar',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () => onRejectRequest?.call(rid),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.subtext,
                      side: BorderSide(color: colors.border),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Rechazar',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            );
          }
          final notif = notifs[i - (hasReqHeader ? 1 + reqCount : 0)];
          return Dismissible(
            key: ValueKey(notif.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              color: Colors.redAccent.withValues(alpha: 0.8),
              child:
                  const AdaptiveIcon(Icons.delete_outline_rounded, color: Colors.white),
            ),
            onDismissed: (_) => onDelete(notif),
            child: _NotifTile(notif: notif),
          );
        },
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final NotificationModel notif;
  const _NotifTile({required this.notif});

  void _onTap(BuildContext context) {
    if (!notif.isRead) {
      ApiService.markNotificationAsRead(notif.id);
    }
    switch (notif.type) {
      case 'update':
      case 'app_update':
        UpdateService.showVersionBottomSheet(context);
        break;
      case 'maintenance':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MaintenanceScreen(message: notif.text),
          ),
        );
        break;
      case 'announcement':
      case 'broadcast':
      case 'system':
      case 'achievement':
      case 'badge':
        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            backgroundColor: const Color(0xFF131722),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFF2A2E3D)),
            ),
            title: Row(
              children: [
                AdaptiveIcon(
                  notif.type == 'badge'
                      ? Icons.workspace_premium_rounded
                      : (notif.type == 'achievement'
                          ? Icons.emoji_events_rounded
                          : Icons.campaign_rounded),
                  color: notif.type == 'badge'
                      ? const Color(0xFFB48AFF)
                      : (notif.type == 'achievement'
                          ? const Color(0xFFFFB300)
                          : const Color(0xFF00C853)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    notif.defaultTitle,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                ),
              ],
            ),
            content: Text(
              notif.text,
              style: const TextStyle(
                  fontSize: 14, color: Color(0xFFB0B3B8), height: 1.45),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Entendido',
                    style: TextStyle(
                        color: Color(0xFF00C853), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
        break;
      case 'dm':
      case 'dm_accepted':
      case 'message':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DmsScreen()),
        );
        break;
      default:
        if (notif.postId != null && notif.postId!.isNotEmpty) {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => CommentsSheet(postId: notif.postId!),
          );
        } else if (notif.actorId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: notif.actorId)),
          );
        }
        break;
    }
  }

  IconData get _icon {
    switch (notif.type) {
      case 'like':
        return Icons.favorite_rounded;
      case 'comment':
        return Icons.chat_bubble_rounded;
      case 'reply':
        return Icons.reply_rounded;
      case 'follow':
        return Icons.person_add_rounded;
      case 'mention':
      case 'mention_comment':
        return Icons.alternate_email_rounded;
      case 'repost':
        return Icons.repeat_rounded;
      case 'dm':
      case 'dm_accepted':
        return Icons.message_rounded;
      case 'new_post':
      case 'post':
        return Icons.dynamic_feed_rounded;
      case 'maintenance':
        return Icons.construction_rounded;
      case 'update':
      case 'app_update':
        return Icons.rocket_launch_rounded;
      case 'announcement':
      case 'broadcast':
        return Icons.campaign_rounded;
      case 'achievement':
        return Icons.emoji_events_rounded;
      case 'badge':
        return Icons.workspace_premium_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _iconColor(AppColors colors) {
    switch (notif.type) {
      case 'like':
        return const Color(0xFFEF4444);
      case 'comment':
      case 'reply':
        return const Color(0xFF3B82F6);
      case 'follow':
        return colors.primary;
      case 'mention':
      case 'mention_comment':
        return const Color(0xFFF59E0B);
      case 'repost':
        return const Color(0xFF10B981);
      case 'dm':
      case 'dm_accepted':
        return colors.secondary;
      case 'new_post':
      case 'post':
        return const Color(0xFF8B5CF6);
      case 'maintenance':
        return const Color(0xFFFF9800);
      case 'update':
        return const Color(0xFF00C853);
      case 'announcement':
      case 'broadcast':
        return const Color(0xFF7C4DFF);
      case 'achievement':
        return const Color(0xFFFFB300);
      case 'badge':
        return const Color(0xFFB48AFF);
      default:
        return colors.subtext;
    }
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes}m';
    if (diff.inHours < 24) return 'Hace ${diff.inHours}h';
    if (diff.inDays < 7) return 'Hace ${diff.inDays}d';
    return 'Hace ${diff.inDays ~/ 7}sem';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textColor = colors.text;
    final subColor = colors.subtext;
    final color = _iconColor(colors);
    final isSys = notif.isSystemNotification;

    return InkWell(
      onTap: () => _onTap(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (isSys)
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: AdaptiveIcon(_icon, color: color, size: 24),
                  )
                else
                  UserAvatar(
                    imageUrl: notif.actorAvatarUrl,
                    username: notif.actorUsername,
                    radius: 24,
                    backgroundColor: colors.primary.withValues(alpha: 0.15),
                    iconColor: colors.primary,
                  ),
                if (!isSys)
                  Positioned(
                    bottom: -2,
                    right: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.bg, width: 2),
                      ),
                      child: AdaptiveIcon(_icon, size: 10, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isSys) ...[
                    Row(
                      children: [
                        Text(
                          notif.defaultTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                        if (notif.type == 'update') ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'NUEVO',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF00C853),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notif.text,
                      style: TextStyle(
                        fontSize: 13,
                        color: textColor,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ] else ...[
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                            fontSize: 14, color: textColor, height: 1.4),
                        children: [
                          TextSpan(
                            text: '@${notif.actorUsername} ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: notif.text),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        _formatDate(notif.createdAt),
                        style: TextStyle(fontSize: 11, color: subColor),
                      ),
                      if (notif.type == 'update') ...[
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () =>
                              UpdateService.showVersionBottomSheet(context),
                          child: const Text(
                            'Ver actualización →',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF00C853),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
