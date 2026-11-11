import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../models/user/user_model.dart';
import '../../theme/app_theme.dart';
import 'tabs/admin_stats_tab.dart';
import 'tabs/admin_users_tab.dart';
import 'tabs/admin_posts_tab.dart';
import 'tabs/admin_reports_tab.dart';
import 'tabs/admin_stickers_tab.dart';
import 'tabs/admin_ads_tab.dart';
import 'tabs/admin_badges_tab.dart';
import 'tabs/admin_logs_tab.dart';
import 'tabs/admin_config_tab.dart';
import 'tabs/admin_anonymous_tab.dart';

const _bg = Color(0xFF000000);
const _surface = Color(0xFF000000);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF9CA5AD);

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with TickerProviderStateMixin {
  UserModel? _myProfile;
  bool _isLoading = true;
  bool _isAuthorized = false;
  bool _permissionCheckFailed = false;
  TabController? _tabCtrl;
  Map<String, dynamic> _stats = {};
  List<_AdminTabItem> _visibleTabs = [];
  String _selectedGroup = 'overview';

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  @override
  void dispose() {
    _tabCtrl?.dispose();
    super.dispose();
  }

  void _initTabController(StaffRole role) {
    final allTabs = _getTabsForRole(role);
    if (!allTabs.any((tab) => tab.group == _selectedGroup)) {
      _selectedGroup = 'overview';
    }
    _visibleTabs = allTabs.where((tab) => tab.group == _selectedGroup).toList();
    _tabCtrl?.dispose();
    _tabCtrl = TabController(length: _visibleTabs.length, vsync: this);
  }

  List<_AdminTabItem> _getTabsForRole(StaffRole role) {
    switch (role) {
      case StaffRole.mod:
        return [
          const _AdminTabItem(id: 'stats', group: 'overview', label: 'Resumen'),
          const _AdminTabItem(
              id: 'posts', group: 'moderation', label: 'Publicaciones'),
          const _AdminTabItem(
              id: 'reports', group: 'moderation', label: 'Reportes'),
          const _AdminTabItem(
              id: 'stickers', group: 'content', label: 'Stickers'),
          const _AdminTabItem(
              id: 'badges', group: 'content', label: 'Insignias'),
          const _AdminTabItem(id: 'logs', group: 'system', label: 'Auditoría'),
        ];
      case StaffRole.admin:
      case StaffRole.dev:
      case StaffRole.owner:
        return [
          const _AdminTabItem(id: 'stats', group: 'overview', label: 'Resumen'),
          const _AdminTabItem(id: 'users', group: 'people', label: 'Usuarios'),
          const _AdminTabItem(
              id: 'posts', group: 'moderation', label: 'Publicaciones'),
          const _AdminTabItem(
              id: 'anonymous', group: 'moderation', label: 'Anónimos'),
          const _AdminTabItem(
              id: 'reports', group: 'moderation', label: 'Reportes'),
          const _AdminTabItem(
              id: 'stickers', group: 'content', label: 'Stickers'),
          const _AdminTabItem(id: 'ads', group: 'content', label: 'Anuncios'),
          const _AdminTabItem(
              id: 'badges', group: 'content', label: 'Insignias'),
          const _AdminTabItem(id: 'logs', group: 'system', label: 'Auditoría'),
          const _AdminTabItem(id: 'config', group: 'system', label: 'Ajustes'),
        ];
      case StaffRole.betatester:
      case StaffRole.none:
        return [];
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
        // A temporary refresh/profile endpoint failure must not turn a known
        // staff account into a false "Access restricted" result.
        final cachedProfile = auth.user;
        if (cachedProfile == null) rethrow;
        profile = UserModel.fromJson(cachedProfile);
        if (profile.staffRole == StaffRole.none) rethrow;
      }
      final role = profile.staffRole;
      final authorized = role != StaffRole.none;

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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: _appBar('Administración'),
        body: const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor)),
      );
    }

    if (!_isAuthorized || _myProfile == null || _tabCtrl == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: _appBar('Administración'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.lock_outline_rounded,
                    size: 40, color: Colors.redAccent),
              ),
              const SizedBox(height: 20),
              Text(
                  _permissionCheckFailed
                      ? 'No se pudieron verificar los permisos'
                      : 'Acceso Restringido',
                  style: const TextStyle(
                      color: _text, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                _permissionCheckFailed
                    ? 'No se pudo comprobar el perfil con el servidor. Revisa tu conexión e inténtalo de nuevo.'
                    : 'Tu cuenta (@${_myProfile?.username ?? "desconocido"}) no cuenta con un rango de staff autorizado (Mod, Admin, Dev u Owner).',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _sub, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _checkAccess,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Comprobar Permisos'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: const Color(0xFF07140B),
                  minimumSize: const Size(180, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    final role = _myProfile!.staffRole;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Administración',
          style: TextStyle(
              color: _text, fontSize: 20, fontWeight: FontWeight.w800),
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(_visibleTabs.length > 1 ? 94 : 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final group in _availableGroups(role))
                      Semantics(
                        selected: _selectedGroup == group.id,
                        child: TextButton(
                          onPressed: () => _selectGroup(group.id, role),
                          style: TextButton.styleFrom(
                            foregroundColor:
                                _selectedGroup == group.id ? _text : _sub,
                          ),
                          child: Text(
                            group.label,
                            style: TextStyle(
                              fontWeight: _selectedGroup == group.id
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              decoration: _selectedGroup == group.id
                                  ? TextDecoration.underline
                                  : TextDecoration.none,
                              decorationColor: const Color(0xFF1D9BF0),
                              decorationThickness: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_visibleTabs.length > 1)
                TabBar(
                  controller: _tabCtrl,
                  labelColor: _text,
                  unselectedLabelColor: _sub,
                  indicatorColor: const Color(0xFF1D9BF0),
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: const Color(0xFF2F3336),
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final tab in _visibleTabs)
                      Tab(height: 46, text: tab.label),
                  ],
                ),
            ],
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
    return _visibleTabs.map((tab) {
      switch (tab.id) {
        case 'stats':
          return AdminStatsTab(
            stats: _stats,
            myProfile: _myProfile,
            onRefresh: _checkAccess,
            onOpenReports: () => _openGroupTab('moderation', 'reports', role),
            onOpenLogs: () => _openGroupTab('system', 'logs', role),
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

  List<_AdminGroup> _availableGroups(StaffRole role) {
    final tabs = _getTabsForRole(role);
    const groups = <_AdminGroup>[
      _AdminGroup('overview', 'Resumen'),
      _AdminGroup('moderation', 'Moderación'),
      _AdminGroup('people', 'Usuarios'),
      _AdminGroup('content', 'Contenido'),
      _AdminGroup('system', 'Sistema'),
    ];
    return groups
        .where((group) => tabs.any((tab) => tab.group == group.id))
        .toList();
  }

  void _selectGroup(String group, StaffRole role) {
    if (_selectedGroup == group) return;
    setState(() {
      _selectedGroup = group;
      _initTabController(role);
    });
  }

  void _openGroupTab(String group, String tabId, StaffRole role) {
    setState(() {
      _selectedGroup = group;
      _initTabController(role);
      final index = _visibleTabs.indexWhere((tab) => tab.id == tabId);
      if (index >= 0) _tabCtrl?.index = index;
    });
  }

  AppBar _appBar(String title) => AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white),
            onPressed: () => Navigator.pop(context)),
        title: Text(title,
            style: const TextStyle(color: _text, fontWeight: FontWeight.w900)),
      );
}

class _AdminTabItem {
  final String id;
  final String group;
  final String label;
  const _AdminTabItem(
      {required this.id, required this.group, required this.label});
}

class _AdminGroup {
  final String id;
  final String label;
  const _AdminGroup(this.id, this.label);
}
