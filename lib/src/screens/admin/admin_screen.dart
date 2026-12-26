import 'package:flutter/material.dart';
import '../../services/system/visible_refresh.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../models/user/user_model.dart';
import 'tabs/admin_stats_tab.dart';
import 'tabs/admin_users_tab.dart';
import 'tabs/admin_posts_tab.dart';
import 'tabs/admin_reports_tab.dart';
import 'tabs/admin_stickers_tab.dart';
import 'tabs/admin_ads_tab.dart';
import 'tabs/admin_requests_tab.dart';
import 'tabs/admin_badges_tab.dart';
import 'tabs/admin_logs_tab.dart';
import 'tabs/admin_config_tab.dart';
import 'tabs/admin_anonymous_tab.dart';
import 'admin_theme.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with TickerProviderStateMixin, VisibleRefresh<AdminScreen> {
  @override
  Future<void> refreshVisibleContent() async {
    if (_isLoading) return;
    if (!_isAuthorized && _permissionCheckFailed) {
      await _checkAccess();
    } else if (_isAuthorized) {
      final stats = await ApiService.getAdminStats();
      if (mounted) setState(() => _stats = stats);
    }
  }

  UserModel? _myProfile;
  bool _isLoading = true;
  bool _isAuthorized = false;
  bool _permissionCheckFailed = false;
  TabController? _tabCtrl;
  Map<String, dynamic> _stats = {};
  List<_AdminTabItem> _tabs = [];
  int _activeIndex = 0;
  final ScrollController _navScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  @override
  void dispose() {
    _tabCtrl?.removeListener(_onTabChanged);
    _tabCtrl?.dispose();
    _navScrollCtrl.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabCtrl == null) return;
    final next = _tabCtrl!.index;
    if (next != _activeIndex && mounted) {
      setState(() => _activeIndex = next);
    }
  }

  void _initTabController(StaffRole role) {
    final prevTabId =
        (_tabs.isNotEmpty && _activeIndex < _tabs.length) ? _tabs[_activeIndex].id : null;
    _tabs = _getTabsForRole(role);
    _tabCtrl?.removeListener(_onTabChanged);
    _tabCtrl?.dispose();

    if (_tabs.isEmpty) {
      _tabCtrl = null;
      _activeIndex = 0;
      return;
    }

    final restoredIndex =
        prevTabId != null ? _tabs.indexWhere((t) => t.id == prevTabId) : 0;
    _activeIndex = restoredIndex >= 0 ? restoredIndex : 0;
    _tabCtrl = TabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: _activeIndex,
    );
    _tabCtrl!.addListener(_onTabChanged);
  }

  List<_AdminTabItem> _getTabsForRole(StaffRole role) {
    switch (role) {
      case StaffRole.mod:
        return const [
          _AdminTabItem(
              id: 'stats', label: 'Resumen', icon: Icons.bar_chart_rounded),
          _AdminTabItem(
              id: 'posts', label: 'Posts', icon: Icons.article_rounded),
          _AdminTabItem(
              id: 'reports', label: 'Reportes', icon: Icons.flag_rounded),
          _AdminTabItem(
              id: 'stickers',
              label: 'Stickers',
              icon: Icons.auto_awesome_rounded),
          _AdminTabItem(
              id: 'badges',
              label: 'Insignias',
              icon: Icons.emoji_events_rounded),
          _AdminTabItem(
              id: 'logs',
              label: 'Auditoría',
              icon: Icons.receipt_long_rounded),
        ];
      case StaffRole.admin:
      case StaffRole.dev:
      case StaffRole.owner:
        return const [
          _AdminTabItem(
              id: 'stats', label: 'Resumen', icon: Icons.bar_chart_rounded),
          _AdminTabItem(
              id: 'users', label: 'Usuarios', icon: Icons.people_rounded),
          _AdminTabItem(
              id: 'posts', label: 'Posts', icon: Icons.article_rounded),
          _AdminTabItem(
              id: 'reports', label: 'Reportes', icon: Icons.flag_rounded),
          _AdminTabItem(
              id: 'anonymous',
              label: 'Anónimos',
              icon: Icons.visibility_rounded),
          _AdminTabItem(
              id: 'stickers',
              label: 'Stickers',
              icon: Icons.auto_awesome_rounded),
          _AdminTabItem(
              id: 'ads', label: 'Anuncios', icon: Icons.campaign_rounded),
          _AdminTabItem(id: 'ad_requests', label: 'Solicitudes de anuncios', icon: Icons.playlist_add_check_rounded),
          _AdminTabItem(id: 'verifications', label: 'Verificados', icon: Icons.verified_outlined),
          _AdminTabItem(
              id: 'badges',
              label: 'Insignias',
              icon: Icons.emoji_events_rounded),
          _AdminTabItem(
              id: 'logs',
              label: 'Auditoría',
              icon: Icons.receipt_long_rounded),
          _AdminTabItem(
              id: 'config', label: 'Ajustes', icon: Icons.settings_rounded),
        ];
      case StaffRole.betatester:
      case StaffRole.none:
        return const [];
    }
  }

  Future<void> _checkAccess() async {
    setState(() => _isLoading = true);
    _permissionCheckFailed = false;
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final userId = auth.currentUserId;

      if (userId == null) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isAuthorized = false;
        });
        return;
      }

      UserModel profile;
      try {
        profile = await ApiService.getProfile(userId);
      } catch (_) {
        final cachedProfile = auth.user;
        if (cachedProfile == null) rethrow;
        profile = UserModel.fromJson(cachedProfile);
        if (profile.staffRole == StaffRole.none) rethrow;
      }
      final role = profile.staffRole;
      final authorized = role != StaffRole.none && role != StaffRole.betatester;

      Map<String, dynamic> stats = {};
      if (authorized) {
        try {
          stats = await ApiService.getAdminStats();
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('No se pudieron cargar las estadísticas: $error'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ));
          }
        }
      }

      if (!mounted) return;
      _initTabController(role);

      setState(() {
        _myProfile = profile;
        _isAuthorized = authorized;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Admin _checkAccess error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isAuthorized = false;
        _permissionCheckFailed = true;
      });
    }
  }

  void _openTabById(String tabId) {
    final index = _tabs.indexWhere((t) => t.id == tabId);
    if (index >= 0 && _tabCtrl != null) {
      _tabCtrl!.animateTo(index);
      setState(() => _activeIndex = index);
    }
  }

  int _badgeCountFor(String tabId) {
    if (tabId == 'reports') {
      return int.tryParse('${_stats['reportsPending'] ?? 0}') ?? 0;
    }
    if (tabId == 'stickers') {
      return int.tryParse('${_stats['stickersPending'] ?? 0}') ?? 0;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: _simpleAppBar(p, 'Panel de Administración'),
        body: Center(child: CircularProgressIndicator(color: p.accent)),
      );
    }

    if (!_isAuthorized || _myProfile == null || _tabCtrl == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: _simpleAppBar(p, 'Panel de Administración'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: p.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: p.error.withValues(alpha: 0.25)),
                  ),
                  child: Center(
                    child: AdaptiveIcon(Icons.lock_outline_rounded,
                        size: 32, color: p.error),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _permissionCheckFailed
                      ? 'No se pudieron verificar los permisos'
                      : 'Acceso Restringido',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _permissionCheckFailed
                      ? 'No se pudo comprobar el perfil con el servidor. Revisa tu conexión e inténtalo de nuevo.'
                      : 'Tu cuenta (@${_myProfile?.username ?? "desconocido"}) no cuenta con un rango de staff autorizado (Mod, Admin, Dev u Owner).',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.subtext, fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _checkAccess,
                  icon: const AdaptiveIcon(Icons.refresh_rounded, size: 18),
                  label: const Text('Comprobar Permisos'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    minimumSize: const Size(190, 46),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final role = _myProfile!.staffRole;
    final hasConfigTab = _tabs.any((t) => t.id == 'config');

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 56,
        centerTitle: false,
        titleSpacing: 4,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
              color: p.text, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Panel de Administración',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.text,
            fontWeight: FontWeight.w700,
            fontSize: 16.5,
            letterSpacing: -0.35,
          ),
        ),
        actions: [
          if (hasConfigTab)
            IconButton(
              tooltip: 'Ajustes del sistema',
              icon: AdaptiveIcon(
                Icons.settings_outlined,
                color: _tabs[_activeIndex].id == 'config'
                    ? p.accent
                    : p.subtext,
                size: 20,
              ),
              onPressed: () => _openTabById('config'),
            ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(
                bottom: BorderSide(color: p.divider, width: 1),
              ),
            ),
            child: ListView.separated(
              controller: _navScrollCtrl,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              itemCount: _tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final tab = _tabs[index];
                final active = index == _activeIndex;
                final badgeCount = _badgeCountFor(tab.id);

                return GestureDetector(
                  onTap: () {
                    _tabCtrl?.animateTo(index);
                    setState(() => _activeIndex = index);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? p.accent : p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active ? p.accent : p.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AdaptiveIcon(
                          tab.icon,
                          size: 14,
                          color: active ? p.onAccent : p.subtext,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tab.label,
                          style: TextStyle(
                            color: active ? p.onAccent : p.text,
                            fontSize: 12.5,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            letterSpacing: -0.15,
                          ),
                        ),
                        if (badgeCount > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: active
                                  ? p.onAccent.withValues(alpha: 0.18)
                                  : p.warning.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$badgeCount',
                              style: TextStyle(
                                color: active ? p.onAccent : p.warning,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        children: _buildViewsForRole(role),
      ),
    );
  }

  List<Widget> _buildViewsForRole(StaffRole role) {
    return _tabs.map((tab) {
      switch (tab.id) {
        case 'stats':
          return AdminStatsTab(
            stats: _stats,
            myProfile: _myProfile,
            onRefresh: _checkAccess,
            onOpenReports: () => _openTabById('reports'),
            onOpenLogs: () => _openTabById('logs'),
          );
        case 'users':
          return AdminUsersTab(myRole: role, onUserModified: _checkAccess);
        case 'posts':
          return const AdminPostsTab();
        case 'anonymous':
          return const AdminAnonymousTab();
        case 'reports':
          return const AdminReportsTab();
        case 'stickers':
          return const AdminStickersTab();
        case 'ad_requests':
          return const AdminRequestsTab(verification: false);
        case 'verifications':
          return const AdminRequestsTab(verification: true);
        case 'ads':
          return const AdminAdsTab();
        case 'badges':
          return const AdminBadgesTab();
        case 'logs':
          return const AdminLogsTab();
        case 'config':
          return AdminConfigTab(role: role);
        default:
          return const SizedBox.shrink();
      }
    }).toList();
  }

  AppBar _simpleAppBar(AdminPalette p, String title) => AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
              color: p.text, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: p.text,
            fontWeight: FontWeight.w700,
            fontSize: 16.5,
            letterSpacing: -0.3,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: p.divider),
        ),
      );
}

class _AdminTabItem {
  final String id;
  final String label;
  final IconData icon;
  const _AdminTabItem({
    required this.id,
    required this.label,
    required this.icon,
  });
}
