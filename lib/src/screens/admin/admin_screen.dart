import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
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
import 'admin_theme.dart';

const _bg = Color(0xFF050706);
const _surface = Color(0xFF0D1411);
const _text = Color(0xFFF2F5F3);
const _sub = Color(0xFF8C9A91);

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
          const _AdminTabItem(
              id: 'stats',
              group: 'overview',
              label: 'Resumen',
              icon: Icons.bar_chart_rounded),
          const _AdminTabItem(
              id: 'posts',
              group: 'moderation',
              label: 'Posts',
              icon: Icons.article_rounded),
          const _AdminTabItem(
              id: 'reports',
              group: 'moderation',
              label: 'Reportes',
              icon: Icons.flag_rounded),
          const _AdminTabItem(
              id: 'stickers',
              group: 'content',
              label: 'Stickers',
              icon: Icons.auto_awesome_rounded),
          const _AdminTabItem(
              id: 'badges',
              group: 'content',
              label: 'Insignias',
              icon: Icons.emoji_events_rounded),
          const _AdminTabItem(
              id: 'logs',
              group: 'system',
              label: 'Auditoría',
              icon: Icons.receipt_long_rounded),
        ];
      case StaffRole.admin:
      case StaffRole.dev:
      case StaffRole.owner:
        return [
          const _AdminTabItem(
              id: 'stats',
              group: 'overview',
              label: 'Resumen',
              icon: Icons.bar_chart_rounded),
          const _AdminTabItem(
              id: 'users',
              group: 'people',
              label: 'Usuarios',
              icon: Icons.people_rounded),
          const _AdminTabItem(
              id: 'posts',
              group: 'moderation',
              label: 'Posts',
              icon: Icons.article_rounded),
          const _AdminTabItem(
              id: 'anonymous',
              group: 'moderation',
              label: 'Anónimos',
              icon: Icons.visibility_rounded),
          const _AdminTabItem(
              id: 'reports',
              group: 'moderation',
              label: 'Reportes',
              icon: Icons.flag_rounded),
          const _AdminTabItem(
              id: 'stickers',
              group: 'content',
              label: 'Stickers',
              icon: Icons.auto_awesome_rounded),
          const _AdminTabItem(
              id: 'ads',
              group: 'content',
              label: 'Anuncios',
              icon: Icons.campaign_rounded),
          const _AdminTabItem(
              id: 'badges',
              group: 'content',
              label: 'Insignias',
              icon: Icons.emoji_events_rounded),
          const _AdminTabItem(
              id: 'logs',
              group: 'system',
              label: 'Auditoría',
              icon: Icons.receipt_long_rounded),
          const _AdminTabItem(
              id: 'config',
              group: 'system',
              label: 'Ajustes',
              icon: Icons.settings_rounded),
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
        appBar: _appBar('Panel de Administración'),
        body: const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor)),
      );
    }

    if (!_isAuthorized || _myProfile == null || _tabCtrl == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: _appBar('Panel de Administración'),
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
                child: const AdaptiveIcon(Icons.lock_outline_rounded,
                    size: 40, color: Colors.redAccent),
              ),
              const SizedBox(height: 20),
              Text(
                  _permissionCheckFailed
                      ? 'No se pudieron verificar los permisos'
                      : 'Acceso Restringido',
                  style: TextStyle(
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
                icon: const AdaptiveIcon(Icons.refresh_rounded),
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
        toolbarHeight: 64,
        centerTitle: false,
        leading: IconButton(
          icon:
              const AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            const Flexible(
              child: Text(
                'Panel de Administración',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _text,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                role.label,
                style: const TextStyle(
                  color: Color(0xFF05120A),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Configuración del sistema',
            icon: const AdaptiveIcon(Icons.settings_outlined, color: _sub, size: 22),
            onPressed: () {
              final groups = _availableGroups(role);
              if (groups.any((g) => g.id == 'sistema')) {
                _selectGroup('sistema', role);
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: role.color.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: role.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: AdaptiveIcon(
                    Icons.admin_panel_settings_rounded,
                    color: role.color,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Centro de control',
                        style: TextStyle(
                          color: _text,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '@${_myProfile!.username} · ${role.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _sub, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar panel',
                  onPressed: _checkAccess,
                  icon: const AdaptiveIcon(Icons.refresh_rounded, color: _sub),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _availableGroups(role).map((group) {
                final selected = _selectedGroup == group.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(group.label),
                    selected: selected,
                    onSelected: (_) => _selectGroup(group.id, role),
                    selectedColor: role.color,
                    backgroundColor: _surface,
                    side: BorderSide(
                      color: selected ? role.color : adminBorder,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : _sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                );
              }).toList(),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: adminBorder),
            ),
            child: TabBar(
              controller: _tabCtrl,
              labelColor: Colors.white,
              unselectedLabelColor: _sub,
              indicator: BoxDecoration(
                color: role.color,
                borderRadius: BorderRadius.circular(12),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              tabs: _visibleTabs
                  .map((tab) => Tab(
                        icon: AdaptiveIcon(tab.icon, size: 16),
                        text: tab.label,
                      ))
                  .toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              children: _buildViewsForRole(role),
            ),
          ),
        ],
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
            icon: const AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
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
  final IconData icon;
  const _AdminTabItem(
      {required this.id,
      required this.group,
      required this.label,
      required this.icon});
}

class _AdminGroup {
  final String id;
  final String label;
  const _AdminGroup(this.id, this.label);
}
