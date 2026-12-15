import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/notifications/push_notification_service.dart';
import '../../services/system/performance_service.dart';
import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/sheets/create_post_bottom_sheet.dart';
import '../../widgets/post/post_card.dart';

import '../../widgets/common/shimmer_loading.dart';
import '../system/maintenance_screen.dart';
import '../profile/profile_screen.dart';
import '../notifications/notifications_screen.dart';
import '../search/search_screen.dart';
import '../chat/dms_screen.dart';
import '../../services/system/update_service.dart';
import '../system/update_panel_screen.dart';
import '../../services/system/app_refresh_service.dart';
import '../../widgets/dialogs/offline_minigame_dialog.dart';
import '../community/communities_screen.dart';
import 'feature_tour_screen.dart';
import '../../widgets/navigation/home_bottom_nav.dart';
import '../../widgets/navigation/kirux_drawer.dart';
import '../../widgets/common/user_avatar.dart';
import '../../widgets/common/liquid_glass.dart';
import '../../utils/url_helper.dart';

export '../../widgets/post/post_card.dart';
export '../../widgets/post/comments_sheet.dart';

class _CustomFeed {
  final String label;
  final String filter;

  const _CustomFeed({required this.label, required this.filter});

  Map<String, String> toJson() => {'label': label, 'filter': filter};

  static _CustomFeed? fromJson(dynamic value) {
    if (value is! Map) return null;
    final label = value['label']?.toString().trim() ?? '';
    final filter = value['filter']?.toString().trim() ?? '';
    if (label.isEmpty ||
        (!RegExp(r'^user:[0-9a-fA-F-]{36}$').hasMatch(filter) &&
            filter != 'likes')) {
      return null;
    }
    return _CustomFeed(label: label, filter: filter);
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  List<PostModel> _posts = [];

  bool _isLoading = false;
  bool _feedRefreshQueued = false;
  bool _hasMore = true;
  bool _isOfflineMode = false;
  bool _offlineGameCheckDone = false;
  bool _featureTourCheckStarted = false;
  static const String _featureTourSeenKey = 'kirux_feature_tour_seen_v1';
  static const int _feedPageSize = 20;
  static const String _customFeedsKey = 'kirux_custom_feeds_v1';
  String? _feedBefore;
  String? _feedBeforePostId;
  int? _feedBeforeScore;
  int _feedOffset = 0;
  final Set<String> _loadedFeedPostIds = <String>{};
  String _currentFilter = 'recientes';
  String _currentMode = 'publico';
  UserModel? _currentUser;
  String? _activeUserId;
  late final TabController _modeTabCtrl;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _feedScrollCtrl = ScrollController();
  final TextEditingController _repostController = TextEditingController();
  bool _dismissedEmailNotice = false;
  List<Map<String, dynamic>> _activeAds = [];
  List<_CustomFeed> _customFeeds = [];
  Timer? _maintenanceTimer;

  @override
  void initState() {
    super.initState();
    _modeTabCtrl = TabController(length: 2, vsync: this);
    unawaited(_loadCustomFeeds());
    _feedScrollCtrl.addListener(_onFeedScroll);
    _modeTabCtrl.addListener(() async {
      if (!_modeTabCtrl.indexIsChanging) {
        final newMode = _modeTabCtrl.index == 0 ? 'publico' : 'anonimos';
        setState(() => _currentMode = newMode);
        final cached = await ApiService.getCachedFeed(
          mode: newMode,
          filter: _currentFilter,
        );
        if (mounted && cached.isNotEmpty && _posts.isEmpty) {
          setState(() {
            _posts = cached;
            _loadedFeedPostIds
              ..clear()
              ..addAll(cached.map((post) => post.id));
          });
        }
        _loadFeed(refresh: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final cached = await ApiService.getCachedFeed(
          mode: _currentMode,
          filter: _currentFilter,
        );
        if (mounted && cached.isNotEmpty && _posts.isEmpty) {
          setState(() {
            _posts = cached;
            _loadedFeedPostIds
              ..clear()
              ..addAll(cached.map((post) => post.id));
          });
        }
      } catch (_) {}

      unawaited(_loadActiveAds());
      unawaited(_loadFeed(refresh: true));
      unawaited(_showOfflineGameOnStartup());
      unawaited(_loadCurrentUser());
      unawaited(_checkEmailNoticeDismissed());

      await _showFirstRunTour();
      if (!mounted) return;

      _listenMaintenance();
      if (mounted) {
        _checkUpdateOnLaunch();
        UpdateService.listenRealtimeUpdates(context);
      }
      unawaited(PushNotificationService.checkInitialMessage());
    });

    AppRefreshService.instance.registerListener('home_feed', () async {
      if (!mounted) return;
      final canRefreshFeed =
          !_feedScrollCtrl.hasClients || _feedScrollCtrl.position.pixels < 500;
      debugPrint(
        '[HomeScreen] Auto-refreshing currentUser info'
        '${canRefreshFeed ? ' and feed' : ' (feed preserved while scrolled)'}...',
      );
      if (canRefreshFeed) await _loadFeed(refresh: true);
      if (mounted) {
        await _loadCurrentUser();
        await _checkEmailNoticeDismissed();
        if (mounted && context.mounted) {
          UpdateService.checkAndNotifyUpdate(
            context,
            silent: true,
            notifyPush: false,
          );
        }
      }
    });
  }

  Future<void> _showFirstRunTour() async {
    if (_featureTourCheckStarted) return;
    _featureTourCheckStarted = true;
    try {
      final userId = await AuthService.getCurrentUserId();
      if (userId == null || userId.isEmpty || !mounted) {
        _featureTourCheckStarted = false;
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_featureTourSeenKey) == true || !mounted) return;
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          builder: (_) => const FeatureTourScreen(),
          fullscreenDialog: true,
        ),
      );
      await prefs.setBool(_featureTourSeenKey, true);
    } catch (error) {
      _featureTourCheckStarted = false;
      debugPrint('home: no se pudo mostrar el tutorial: $error');
    }
  }

  Future<void> _showOfflineGameOnStartup() async {
    if (_offlineGameCheckDone) return;
    _offlineGameCheckDone = true;
    final reachable = await ApiService.hasNetworkConnection();
    if (!reachable && mounted) {
      await OfflineMinigameDialog.show(context);
    }
  }

  Future<void> _checkEmailNoticeDismissed() async {
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final uid = auth.currentUserId;
      if (uid != null) {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool('kirux_email_dismissed_$uid') == true) {
          if (mounted) setState(() => _dismissedEmailNotice = true);
        }
      }
    } catch (_) {}
  }

  Future<void> _checkUpdateOnLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final welcome = prefs.getBool('kirux_update_pending_welcome') ?? false;
      if (welcome && mounted) {
        await prefs.setBool('kirux_update_pending_welcome', false);
        _showWelcomeSnackBar();
      }
      if (mounted) {
        await UpdateService.checkAndNotifyUpdate(context);
      }
      debugPrint('home: checkUpdateOnLaunch done');
    } catch (e) {
      debugPrint('home: checkUpdateOnLaunch error=$e');
    }
  }

  void _showWelcomeSnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            AdaptiveIcon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            SizedBox(width: 8),
            Text('Kirux actualizado correctamente'),
          ],
        ),
        backgroundColor: AppTheme.primaryColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _listenMaintenance() {
    _maintenanceTimer?.cancel();
    _maintenanceTimer = Timer.periodic(const Duration(minutes: 2), (_) async {
      if (!mounted) return;
      try {
        final status = await ApiService.getMaintenanceStatus();
        if (status['enabled'] == true && mounted) {
          final msg = status['message']?.toString() ?? '';
          await PushNotificationService.showLocalNotification(
            title: 'Kirux — Mantenimiento',
            body: msg.isEmpty ? 'Kirux entrará en mantenimiento pronto' : msg,
            payloadData: {'type': 'maintenance', 'message': msg},
          );
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (_) => MaintenanceScreen(message: msg),
              ),
              (route) => false,
            );
          }
        }
      } catch (_) {}
    });
  }

  Future<void> _loadCurrentUser() async {
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final uid = auth.user?['id']?.toString();
      if (uid == null) return;
      final user = await ApiService.getProfile(uid);
      if (mounted) setState(() => _currentUser = user);
    } catch (_) {}
  }

  final Set<String> _trackedAdImpressions = <String>{};
  final Set<String> _dismissedAdIds = <String>{};

  static final List<Map<String, dynamic>> _officialFallbackAds = [
    {
      'id': 'official_kirux_ads_promo',
      'title': '¡Impulsa tu proyecto en Kirux Ads!',
      'content':
          'Llega a miles de usuarios activos con publicidad nativa, transparente y sin algoritmos abusivos.',
      'image_url': 'https://www.kirux.eu/media/ads-meta-preview-card.png',
      'target_url': 'https://www.kirux.eu/ads',
      'is_campaign': true,
      'user': {
        'username': 'kiruxads',
        'full_name': 'Kirux Ads',
        'avatar_url': 'https://www.kirux.eu/media/favicon.png',
        'is_verified': true,
      },
    },
    {
      'id': 'official_kirux_community',
      'title': 'Comunidad Oficial de Kirux',
      'content':
          'Conecta con otros creadores, comparte opiniones y descubre las últimas novedades sin censura ni filtros artificiales.',
      'image_url': 'https://www.kirux.eu/media/login-kirux-cards-hero.png',
      'target_url': 'https://www.kirux.eu',
      'is_campaign': true,
      'user': {
        'username': 'kirux',
        'full_name': 'Kirux Oficial',
        'avatar_url': 'https://www.kirux.eu/media/favicon.png',
        'is_verified': true,
      },
    },
    {
      'id': 'official_kirux_apps',
      'title': 'Descarga Kirux para todos tus dispositivos',
      'content':
          'Disponible en iOS, Android, Windows y Linux. Sincronización instantánea y privacidad total.',
      'image_url': 'https://www.kirux.eu/media/bannertrabaja.jpg',
      'target_url': 'https://www.kirux.eu/#downloads',
      'is_campaign': true,
      'user': {
        'username': 'kiruxapp',
        'full_name': 'Kirux Multiplataforma',
        'avatar_url': 'https://www.kirux.eu/media/favicon.png',
        'is_verified': true,
      },
    },
  ];

  Map<String, dynamic>? _getAdData(int adIndex) {
    if (_activeAds.isNotEmpty) {
      return _activeAds[adIndex % _activeAds.length];
    }
    if (_officialFallbackAds.isNotEmpty) {
      return _officialFallbackAds[adIndex % _officialFallbackAds.length];
    }
    return null;
  }

  Map<String, dynamic>? _adsterraConfig;

  Future<void> _loadActiveAds() async {
    try {
      final results = await Future.wait([
        ApiService.getActiveAds(),
        ApiService.getAdsterraConfig(),
      ]);
      final ads = results[0] as List<Map<String, dynamic>>;
      final adsterra = results[1] as Map<String, dynamic>?;
      if (mounted) {
        setState(() {
          _activeAds = ads;
          _adsterraConfig = adsterra;
        });
        if (ads.isNotEmpty) {
          final adId = ads.first['id']?.toString() ?? '';
          if (adId.isNotEmpty && !_trackedAdImpressions.contains(adId)) {
            _trackedAdImpressions.add(adId);
            unawaited(ApiService.registerAdImpression(adId));
          }
        }
      }
    } catch (_) {}
  }

  void _onFeedScroll() {
    if (!_feedScrollCtrl.hasClients ||
        _currentIndex != 0 ||
        _isLoading ||
        !_hasMore) {
      return;
    }
    if (_feedScrollCtrl.position.extentAfter < 700) {
      unawaited(_loadFeed());
    }
  }

  @override
  void dispose() {
    _maintenanceTimer?.cancel();
    _maintenanceTimer = null;
    AppRefreshService.instance.unregisterListener('home_feed');
    UpdateService.disposeRealtime();
    _modeTabCtrl.dispose();
    _feedScrollCtrl.dispose();
    _repostController.dispose();
    super.dispose();
  }

  Future<void> _loadFeed({bool refresh = false}) async {
    if (_isLoading) {
      if (refresh) _feedRefreshQueued = true;
      return;
    }
    final requestFilter = _currentFilter;
    final requestMode = _currentMode;
    if (refresh) {
      _feedBefore = null;
      _feedBeforePostId = null;
      _feedBeforeScore = null;
      _feedOffset = 0;
      setState(() {
        _hasMore = true;
      });
    } else if (!_hasMore) {
      return;
    }
    setState(() => _isLoading = true);
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      String? userId = auth.user?['id']?.toString() ?? auth.currentUserId;

      if (userId == null || userId.isEmpty) {
        for (int i = 0; i < 6; i++) {
          await Future.delayed(const Duration(milliseconds: 500));
          userId = auth.user?['id']?.toString() ?? auth.currentUserId;
          userId ??= await AuthService.getCurrentUserId();
          if (userId != null && userId.isNotEmpty) break;
        }
      }

      final cursorPagination =
          requestFilter == 'recientes' ||
          requestFilter == 'siguiendo' ||
          requestFilter == 'populares';
      final newPosts = await ApiService.getFeed(
        userId ?? '',
        filter: requestFilter,
        mode: requestMode,
        before: !refresh && cursorPagination ? _feedBefore : null,
        beforeId: !refresh && cursorPagination ? _feedBeforePostId : null,
        beforeScore: !refresh && requestFilter == 'populares'
            ? _feedBeforeScore
            : null,
        limit: _feedPageSize,
        offset: !refresh && !cursorPagination ? _feedOffset : 0,
      );

      if (!mounted) return;
      if (requestFilter != _currentFilter || requestMode != _currentMode) {
        _feedRefreshQueued = true;
        return;
      }
      if (newPosts.isNotEmpty) {
        if (cursorPagination) {
          final cursorPost = newPosts.last;
          _feedBefore = cursorPost.createdAt.toIso8601String();
          _feedBeforePostId = cursorPost.id;
          if (_currentFilter == 'populares') {
            _feedBeforeScore =
                cursorPost.likeCount * 2 + cursorPost.commentCount * 3;
          }
        } else {
          _feedOffset += newPosts.length;
        }
      }
      final prefs = await SharedPreferences.getInstance();
      final muted = prefs.getStringList('kirux_muted_words') ?? [];
      final filteredPosts = newPosts.where((p) {
        if (requestMode == 'anonimos' && !p.isAnonymous) return false;
        if (requestMode == 'publico' && p.isAnonymous) return false;
        if (muted.isEmpty) return true;
        final c = p.content.toLowerCase();
        for (final m in muted) {
          if (m.trim().isNotEmpty && c.contains(m.trim().toLowerCase())) {
            return false;
          }
        }
        return true;
      }).toList();
      final additions = refresh
          ? filteredPosts
          : filteredPosts
                .where((post) => !_loadedFeedPostIds.contains(post.id))
                .toList(growable: false);

      setState(() {
        _isOfflineMode = false;
        if (refresh) {
          _posts = filteredPosts;
          _loadedFeedPostIds
            ..clear()
            ..addAll(filteredPosts.map((post) => post.id));
        } else {
          _loadedFeedPostIds.addAll(additions.map((post) => post.id));
          _posts.addAll(additions);
        }
        _hasMore =
            newPosts.length >= _feedPageSize &&
            (refresh || additions.isNotEmpty);
      });
    } catch (e) {
      debugPrint('Feed error: $e');
      if (!mounted) return;

      final errStr = e.toString().toLowerCase();
      final isOffline =
          errStr.contains('socket') ||
          errStr.contains('network') ||
          errStr.contains('timeout') ||
          errStr.contains('clientexception') ||
          errStr.contains('failed host lookup') ||
          errStr.contains('conexión') ||
          errStr.contains('connection');

      if (requestFilter != _currentFilter || requestMode != _currentMode) {
        _feedRefreshQueued = true;
        return;
      }
      final cached = await ApiService.getCachedFeed(
        mode: requestMode,
        filter: requestFilter,
      );
      if (mounted) {
        setState(() {
          if (cached.isNotEmpty) {
            _posts = cached;
            _loadedFeedPostIds
              ..clear()
              ..addAll(cached.map((post) => post.id));
          }
          if (isOffline) {
            _isOfflineMode = true;
          }
        });
      }

      if (mounted) {
        final errStr = e.toString().toLowerCase();
        final isOffline =
            errStr.contains('socket') ||
            errStr.contains('network') ||
            errStr.contains('timeout') ||
            errStr.contains('clientexception') ||
            errStr.contains('failed host lookup') ||
            errStr.contains('conexión');

        if (_posts.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const AdaptiveIcon(
                    Icons.wifi_off_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isOffline
                          ? 'Modo sin conexión: mostrando publicaciones guardadas'
                          : 'No se pudo actualizar el feed en este momento',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF374151),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isOffline
                    ? 'No hay conexión a internet. Comprueba tu red y reintenta.'
                    : 'Error al conectar con el servidor',
              ),
              backgroundColor: AppTheme.errorColor,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        if (_feedRefreshQueued) {
          _feedRefreshQueued = false;
          unawaited(_loadFeed(refresh: true));
        }
      }
    }
  }

  Future<void> _toggleLike(PostModel post) async {
    final i = _posts.indexWhere((p) => p.id == post.id);
    if (i < 0) return;
    final current = _posts[i];
    final bool newHasLiked = !current.userHasLiked;
    final int newCount = newHasLiked
        ? current.likeCount + 1
        : (current.likeCount > 0 ? current.likeCount - 1 : 0);

    setState(() {
      _posts[i] = current.copyWith(
        likeCount: newCount,
        userHasLiked: newHasLiked,
      );
    });

    try {
      await ApiService.toggleLike(post.id);
    } catch (e) {
      if (mounted) {
        setState(() {
          final idx = _posts.indexWhere((p) => p.id == post.id);
          if (idx >= 0) {
            _posts[idx] = current;
          }
        });
        final rawMsg = e
            .toString()
            .replaceFirst(RegExp(r'^Exception:\s*'), '')
            .trim();
        final cleanMsg =
            rawMsg.isNotEmpty &&
                !rawMsg.toLowerCase().contains('column') &&
                !rawMsg.toLowerCase().contains('syntax')
            ? rawMsg
            : 'No se pudo actualizar el me gusta. Inténtalo de nuevo.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(cleanMsg),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  Future<void> _onSharePost(PostModel post) async {
    try {
      final appLink = 'https://kirux.eu/post/${post.id}';
      final text = post.cleanContent.isEmpty
          ? appLink
          : '${post.cleanContent}\n\n$appLink';
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo compartir'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _onRepost(PostModel post) async {
    if (post.isAnonymous) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se puede repostear contenido anónimo'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
      return;
    }
    _repostController.clear();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final colors = AppColors.of(context);
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.cardElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Repostear',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '¿Qué opinas de este post?',
                  style: TextStyle(fontSize: 14, color: colors.subtext),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _repostController,
                  maxLines: 4,
                  autofocus: true,
                  style: TextStyle(color: colors.text),
                  decoration: InputDecoration(
                    hintText: 'Escribe tu opinión...',
                    hintStyle: TextStyle(
                      color: colors.subtext.withValues(alpha: 0.7),
                    ),
                    filled: true,
                    fillColor: colors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final text = _repostController.text.trim();
                    final opinion = text.isNotEmpty
                        ? '\n\n[Repost opinion]: $text'
                        : '';
                    final targetAuthor =
                        post.repostInfo?.originalAuthor ?? post.username;
                    final targetContent =
                        post.repostInfo?.originalContent ?? post.cleanContent;
                    final finalContent =
                        'RT @$targetAuthor: $targetContent$opinion';
                    Navigator.pop(ctx);
                    _repostController.clear();
                    try {
                      await ApiService.repostPost(post.id, finalContent);
                      _loadFeed(refresh: true);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('¡Post republicado!'),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: colors.primary,
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error: $e'),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: AppTheme.errorColor,
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Repostear',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final activeId = auth.currentUserId;

    if (_activeUserId != null && _activeUserId != activeId) {
      _activeUserId = activeId;
      _posts = [];
      _loadedFeedPostIds.clear();
      _currentUser = null;
      _hasMore = true;
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadFeed(refresh: true);
          _loadCurrentUser();
        }
      });
    } else if (_activeUserId == null && activeId != null) {
      _activeUserId = activeId;
    }

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        extendBody: true,
        drawer: KiruxDrawer(
          currentUser: _currentUser,
          onProfileTap: () => setState(() => _currentIndex = 4),
          onCommunitiesTap: () => setState(() => _currentIndex = 3),
        ),
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          key: ValueKey('user_stack_${activeId ?? "anon"}'),
          index: _currentIndex,
          children: [
            _buildFeedPage(),
            DmsScreen(
              key: ValueKey('dms_${activeId ?? "anon"}'),
              userId: activeId,
            ),
            const UpdatePanelScreen(),
            const CommunitiesScreen(),
            ProfileScreen(
              key: ValueKey('profile_${activeId ?? "anon"}'),
              userId: activeId,
              isMainTab: true,
              onBackToHome: () => setState(() => _currentIndex = 0),
            ),
          ],
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  Widget _buildBottomNav() {
    return HomeBottomNav(
      currentIndex: _currentIndex,
      onHomeTap: () {
        if (_currentIndex == 0) {
          if (_feedScrollCtrl.hasClients) {
            _feedScrollCtrl.animateTo(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
          _loadFeed(refresh: true);
        } else {
          setState(() => _currentIndex = 0);
        }
      },
      onMessagesTap: () {
        if (_currentIndex == 1) {
          AppRefreshService.instance.triggerAutoRefresh(
            reason: 'nav_tap_dms',
            force: true,
          );
        } else {
          setState(() => _currentIndex = 1);
        }
      },
      onCreatePostTap: _showCreatePost,
      onCommunitiesTap: () => setState(() => _currentIndex = 3),
      onProfileTap: () {
        if (_currentIndex == 4) {
          AppRefreshService.instance.triggerAutoRefresh(
            reason: 'nav_tap_profile',
            force: true,
          );
        } else {
          setState(() => _currentIndex = 4);
        }
      },
    );
  }

  void _showCreatePost() async {
    final posted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (_) => CreatePostBottomSheet(
        currentUser: _currentUser,
        initialIsAnonymous: _currentMode == 'anonimos',
        onPosted: () => _loadFeed(refresh: true),
      ),
    );

    if (posted == true && mounted) {
      final colors = AppColors.of(context);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFF00C853),
                  shape: BoxShape.circle,
                ),
                child: const AdaptiveIcon(Icons.check, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  '¡Tu publicación ha sido compartida con éxito! 🎉',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: colors.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: const Color(0xFF00C853).withValues(alpha: 0.5),
            ),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _selectFeedPill({
    required String mode,
    required String filter,
  }) async {
    if (_currentMode == mode && _currentFilter == filter) return;
    setState(() {
      _currentMode = mode;
      _currentFilter = filter;
    });
    final targetTab = mode == 'anonimos' ? 1 : 0;
    if (_modeTabCtrl.index != targetTab) {
      _modeTabCtrl.index = targetTab;
    }
    final cached = await ApiService.getCachedFeed(
      mode: mode,
      filter: filter,
    );
    if (mounted && cached.isNotEmpty && _posts.isEmpty) {
      setState(() {
        _posts = cached;
        _loadedFeedPostIds
          ..clear()
          ..addAll(cached.map((post) => post.id));
      });
    }
    unawaited(_loadFeed(refresh: true));
  }

  Future<void> _loadCustomFeeds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_customFeedsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException('La lista de feeds guardados no es válida');
      }
      final feeds = decoded
          .map(_CustomFeed.fromJson)
          .whereType<_CustomFeed>()
          .toList(growable: false);
      if (mounted) setState(() => _customFeeds = feeds);
    } catch (error) {
      debugPrint('Custom feeds could not be loaded: $error');
    }
  }

  Future<void> _persistCustomFeeds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _customFeedsKey,
        jsonEncode(_customFeeds.map((feed) => feed.toJson()).toList()),
      );
    } catch (error) {
      debugPrint('Custom feeds could not be saved: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el feed en este dispositivo.')),
      );
    }
  }

  Future<void> _showCustomFeedCreator() async {
    final usernameController = TextEditingController();
    var type = 'likes';
    final draft = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Añadir feed'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                value: 'likes',
                groupValue: type,
                title: const Text('Publicaciones que me gustan'),
                contentPadding: EdgeInsets.zero,
                onChanged: (value) => setDialogState(() => type = value!),
              ),
              RadioListTile<String>(
                value: 'user',
                groupValue: type,
                title: const Text('Publicaciones de una cuenta'),
                contentPadding: EdgeInsets.zero,
                onChanged: (value) => setDialogState(() => type = value!),
              ),
              if (type == 'user')
                TextField(
                  controller: usernameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de usuario',
                    prefixText: '@',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: type == 'user' &&
                      usernameController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, {
                        'type': type,
                        'username': usernameController.text.trim(),
                      }),
              child: const Text('Añadir'),
            ),
          ],
        ),
      ),
    );
    final username = usernameController.text.trim().replaceFirst('@', '');
    usernameController.dispose();
    if (draft == null || !mounted) return;

    late final _CustomFeed feed;
    if (draft['type'] == 'user') {
      try {
        final user = await ApiService.getProfileByUsername(username);
        if (!mounted) return;
        if (user == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se encontró esa cuenta.')),
          );
          return;
        }
        feed = _CustomFeed(label: '@${user.username}', filter: 'user:${user.id}');
      } catch (error) {
        debugPrint('Custom feed user lookup failed: $error');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo buscar esa cuenta.')),
          );
        }
        return;
      }
    } else {
      feed = const _CustomFeed(label: 'Me gustan', filter: 'likes');
    }

    final existing = _customFeeds.where((item) => item.filter == feed.filter);
    if (existing.isEmpty) {
      setState(() => _customFeeds = [..._customFeeds, feed]);
      await _persistCustomFeeds();
    }
    await _selectFeedPill(mode: 'publico', filter: feed.filter);
  }

  Future<void> _removeCustomFeed(_CustomFeed feed) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitar feed'),
        content: Text('¿Quieres quitar «${feed.label}» de la barra?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (remove != true || !mounted) return;
    setState(() {
      _customFeeds.removeWhere((item) => item.filter == feed.filter);
    });
    await _persistCustomFeeds();
    if (_currentFilter == feed.filter) {
      await _selectFeedPill(mode: 'publico', filter: 'algoritmo');
    }
  }

  Widget _buildFeedPill({
    required AppColors colors,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 8, 13, 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? colors.text : colors.subtext,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 3,
                width: isSelected ? 30 : 0,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedPage() {
    final colors = AppColors.of(context);
    final appBarBg = colors.surface;

    return RefreshIndicator(
      onRefresh: () => _loadFeed(refresh: true),
      color: colors.primary,
      child: CustomScrollView(
        controller: _feedScrollCtrl,
        slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            backgroundColor: appBarBg.withValues(alpha: 0.92),
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            centerTitle: true,
            leadingWidth: 56,
            leading: Center(
              child: GestureDetector(
                onTap: () => _scaffoldKey.currentState?.openDrawer(),
                child: UserAvatar(
                  imageUrl: _currentUser?.avatarUrl ??
                      context.read<AuthService>().user?['avatar_url']?.toString(),
                  username: _currentUser?.username ??
                      context.read<AuthService>().user?['username']?.toString(),
                  radius: 17,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            title: GestureDetector(
              onTap: () => UpdateService.showVersionBottomSheet(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(4),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/favicon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Kirux',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: colors.text,
                      fontSize: 20,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (_isOfflineMode)
                IconButton(
                  icon: AdaptiveIcon(
                    Icons.sports_esports_rounded,
                    color: colors.subtext,
                    size: 22,
                  ),
                  tooltip: 'Minijuego Offline',
                  onPressed: () => OfflineMinigameDialog.show(context),
                ),
              IconButton(
                icon: AdaptiveIcon(
                  Icons.search_rounded,
                  color: colors.text,
                  size: 23,
                ),
                tooltip: 'Buscar',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
              ),
              NotificationBadge(
                child: IconButton(
                  icon: AdaptiveIcon(
                    Icons.notifications_none_rounded,
                    color: colors.text,
                    size: 23,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: LiquidGlassSurface(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      tintColor: colors.isDark
                          ? const Color(0x66080C0A)
                          : const Color(0x99FFFFFF),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                        children: [
                          _buildFeedPill(
                            colors: colors,
                            label: 'Para ti',
                            isSelected: _currentMode == 'publico' &&
                                _currentFilter == 'algoritmo',
                            onTap: () => _selectFeedPill(
                              mode: 'publico',
                              filter: 'algoritmo',
                            ),
                          ),
                          _buildFeedPill(
                            colors: colors,
                            label: 'Siguiendo',
                            isSelected: _currentMode == 'publico' &&
                                _currentFilter == 'siguiendo',
                            onTap: () => _selectFeedPill(
                              mode: 'publico',
                              filter: 'siguiendo',
                            ),
                          ),
                          _buildFeedPill(
                            colors: colors,
                            label: 'Anónimos',
                            isSelected: _currentMode == 'anonimos',
                            onTap: () => _selectFeedPill(
                              mode: 'anonimos',
                              filter: _currentFilter,
                            ),
                          ),
                          _buildFeedPill(
                            colors: colors,
                            label: 'Populares',
                            isSelected: _currentMode == 'publico' &&
                                _currentFilter == 'populares',
                            onTap: () => _selectFeedPill(
                              mode: 'publico',
                              filter: 'populares',
                            ),
                          ),
                          ..._customFeeds.map(
                            (feed) => GestureDetector(
                              onLongPress: () => _removeCustomFeed(feed),
                              child: _buildFeedPill(
                                colors: colors,
                                label: feed.label,
                                isSelected: _currentMode == 'publico' &&
                                    _currentFilter == feed.filter,
                                onTap: () => _selectFeedPill(
                                  mode: 'publico',
                                  filter: feed.filter,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 2),
                            child: IconButton(
                              tooltip: 'Añadir feed',
                              onPressed: _showCustomFeedCreator,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              icon: AdaptiveIcon(
                                Icons.add_rounded,
                                size: 21,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Actualizar publicaciones',
                    onPressed: _isLoading
                        ? null
                        : () => _loadFeed(refresh: true),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    icon: _RefreshSpin(
                      isLoading: _isLoading,
                      child: AdaptiveIcon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: colors.subtext.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Consumer<AuthService>(
            builder: (context, auth, _) {
              final userEmail = auth.user?['email']?.toString() ?? '';
              final hasRealEmail =
                  userEmail.isNotEmpty &&
                  !userEmail.endsWith('@kirux.eu') &&
                  userEmail.contains('@');
              if (hasRealEmail || _dismissedEmailNotice) {
                return const SliverToBoxAdapter(child: SizedBox.shrink());
              }
              return SliverToBoxAdapter(
                child: _buildMissingEmailBanner(colors, auth),
              );
            },
          ),

          SliverToBoxAdapter(
            child: _buildNativeAdPost(colors, adIndex: 0),
          ),

          if (_isOfflineMode)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: Theme.of(context).brightness == Brightness.dark
                        ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                        : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const AdaptiveIcon(
                        Icons.wifi_off_rounded,
                        size: 18,
                        color: Color(0xFFF59E0B),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _posts.isNotEmpty
                                ? 'Modo sin conexión'
                                : 'Sin conexión a internet',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _posts.isNotEmpty
                                ? 'Mostrando publicaciones guardadas'
                                : '¡Diviértete con el minijuego integrado!',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.subtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => OfflineMinigameDialog.show(context),
                      icon: const AdaptiveIcon(Icons.sports_esports_rounded, size: 15),
                      label: const Text(
                        'Jugar 🎮',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_isLoading && _posts.isEmpty)
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => const PostSkeletonCard(),
                childCount: 3,
              ),
            )
          else if (_posts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyFeed(colors),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index == _posts.length) {
                  return _hasMore
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 20,
                            horizontal: 16,
                          ),
                          child: Center(
                            child: OutlinedButton.icon(
                              onPressed: _isLoading ? null : () => _loadFeed(),
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const AdaptiveIcon(
                                      Icons.arrow_downward_rounded,
                                      size: 18,
                                    ),
                              label: const Text('Cargar más publicaciones'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primaryColor,
                                side: const BorderSide(
                                  color: AppTheme.primaryColor,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 28,
                            horizontal: 20,
                          ),
                          child: Center(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              children: [
                                Text(
                                  'Has llegado al final 🎉',
                                  style: TextStyle(
                                    color: colors.subtext,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _loadFeed(),
                                  icon: const AdaptiveIcon(
                                    Icons.refresh_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Buscar más antiguos'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.primaryColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                }
                final position = index + 1;
                final isAdsterraInterval = position % 21 == 9;
                final isAdsPanelInterval = position % 21 == 0;

                Widget? adWidget;
                if (isAdsterraInterval) {
                  adWidget = _buildAdsterraAdPost(colors, adIndex: position ~/ 21);
                } else if (isAdsPanelInterval) {
                  adWidget = _buildNativeAdPost(colors, adIndex: 1 + (position ~/ 21));
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      key: ValueKey(_posts[index].id),
                      child: PostCard(
                        post: _posts[index],
                        currentUser: _currentUser,
                        onLikeToggled: () => _toggleLike(_posts[index]),
                        onDeleted: () => _loadFeed(refresh: true),
                        onShare: () => _onSharePost(_posts[index]),
                        onRepost: () => _onRepost(_posts[index]),
                        onEdited: () => _loadFeed(refresh: true),
                      ),
                    ),
                    if (adWidget != null) adWidget,
                  ],
                );
              }, childCount: _posts.length + 1),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyFeed(AppColors colors) {
    final title = _isOfflineMode
        ? 'No hay publicaciones guardadas'
        : _currentMode == 'anonimos'
        ? 'Aún no hay publicaciones anónimas'
        : _currentFilter == 'siguiendo'
        ? 'Tu feed de Siguiendo está tranquilo'
        : _currentFilter == 'recientes'
        ? 'No hay publicaciones recientes'
        : _currentFilter == 'populares'
        ? 'Todavía no hay publicaciones populares'
        : 'El feed está tranquilo';
    final description = _isOfflineMode
        ? 'Cuando vuelvas a tener conexión, podrás cargar las publicaciones nuevas.'
        : _currentFilter == 'siguiendo'
        ? 'Sigue algunas cuentas y sus publicaciones aparecerán aquí.'
        : 'Sé quien lo empiece: comparte algo con la comunidad.';
    final emptyIcon = _isOfflineMode
        ? Icons.cloud_off_rounded
        : _currentMode == 'anonimos'
        ? Icons.masks_rounded
        : Icons.dynamic_feed_rounded;

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: colors.border.withValues(alpha: 0.7)),
              boxShadow: colors.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.primary.withValues(alpha: 0.12),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: AdaptiveIcon(emptyIcon, size: 34, color: colors.primary),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_isOfflineMode)
                      ElevatedButton.icon(
                        onPressed: () => OfflineMinigameDialog.show(context),
                        icon: const AdaptiveIcon(
                          Icons.sports_esports_rounded,
                          size: 18,
                        ),
                        label: const Text('Jugar sin conexión'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          minimumSize: const Size(48, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      )
                    else
                      ElevatedButton.icon(
                        onPressed: _showCreatePost,
                        icon: const AdaptiveIcon(Icons.add_rounded, size: 19),
                        label: Text(
                          _currentMode == 'anonimos'
                              ? 'Publicar anónimamente'
                              : 'Crear publicación',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          minimumSize: const Size(48, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () {
                              if (_currentFilter != 'algoritmo') {
                                setState(() => _currentFilter = 'algoritmo');
                              }
                              _loadFeed(refresh: true);
                            },
                      icon: AdaptiveIcon(
                        _currentFilter == 'algoritmo'
                            ? Icons.refresh_rounded
                            : Icons.auto_awesome_rounded,
                        size: 17,
                      ),
                      label: Text(
                        _currentFilter == 'algoritmo'
                            ? 'Actualizar'
                            : 'Ver Para ti',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        minimumSize: const Size(48, 44),
                        side: BorderSide(
                          color: colors.primary.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissingEmailBanner(AppColors colors, AuthService auth) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: AdaptiveIcon(
                  Icons.mark_email_unread_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Protege tu cuenta con tu correo',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Aún no has vinculado tu correo electrónico. Agrégalo para iniciar sesión más fácil y recuperar tu contraseña.',
                      style: TextStyle(
                        color: colors.subtext,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: AdaptiveIcon(
                  Icons.close_rounded,
                  size: 18,
                  color: colors.subtext,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () async {
                  setState(() => _dismissedEmailNotice = true);
                  final uid = auth.currentUserId;
                  if (uid != null) {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('kirux_email_dismissed_$uid', true);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () async {
                  setState(() => _dismissedEmailNotice = true);
                  final uid = auth.currentUserId;
                  if (uid != null) {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('kirux_email_dismissed_$uid', true);
                  }
                },
                child: Text(
                  'Más tarde',
                  style: TextStyle(color: colors.subtext, fontSize: 12.5),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _showAddEmailSheet(context, auth, colors),
                icon: const AdaptiveIcon(Icons.add_rounded, size: 16),
                label: const Text(
                  'Vincular correo',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddEmailSheet(
    BuildContext context,
    AuthService auth,
    AppColors colors,
  ) {
    final emailCtrl = TextEditingController();
    bool isSaving = false;
    String? errText;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: colors.cardElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.subtext.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AdaptiveIcon(
                        Icons.mail_outline_rounded,
                        color: colors.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vincular correo electrónico',
                            style: TextStyle(
                              color: colors.text,
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Se asociará a tu cuenta @${auth.user?['username'] ?? ''}',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Introduce tu correo personal. Te permitirá iniciar sesión con él o con tu usuario, y recuperar tu clave si la olvidas.',
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autofocus: true,
                  style: TextStyle(color: colors.text, fontSize: 15),
                  decoration: InputDecoration(
                    labelText: 'Correo electrónico',
                    hintText: 'ejemplo@correo.com',
                    prefixIcon: AdaptiveIcon(
                      Icons.alternate_email_rounded,
                      color: colors.primary,
                    ),
                    errorText: errText,
                    filled: true,
                    fillColor: colors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final cleanEmail = emailCtrl.text
                              .trim()
                              .toLowerCase();
                          if (cleanEmail.isEmpty ||
                              !cleanEmail.contains('@') ||
                              !cleanEmail.contains('.')) {
                            setSheetState(
                              () => errText = 'Introduce un correo válido',
                            );
                            return;
                          }
                          setSheetState(() {
                            isSaving = true;
                            errText = null;
                          });
                          try {
                            final fullName =
                                auth.user?['full_name']?.toString() ??
                                auth.user?['username']?.toString() ??
                                '';
                            final username =
                                auth.user?['username']?.toString() ?? '';

                            await auth.updateLocalEmail(cleanEmail);
                            final uid = auth.currentUserId;
                            if (uid != null) {
                              final prefs =
                                  await SharedPreferences.getInstance();
                              await prefs.setBool(
                                'kirux_email_dismissed_$uid',
                                true,
                              );
                            }
                            if (mounted) {
                              setState(() => _dismissedEmailNotice = true);
                            }

                            await ApiService.updateProfile(
                              fullName: fullName,
                              username: username,
                              email: cleanEmail,
                            ).catchError((_) {});

                            await auth.refreshProfile();

                            if (context.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Correo vinculado con éxito 📩',
                                  ),
                                  backgroundColor: Color(0xFF00C853),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() {
                              isSaving = false;
                              errText = e.toString().replaceAll(
                                'Exception: ',
                                '',
                              );
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Guardar y Vincular',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNativeAdPost(AppColors colors, {int adIndex = 0}) {
    final ad = _getAdData(adIndex);
    if (ad == null) return const SizedBox.shrink();

    final adId = ad['id']?.toString() ?? 'ad_$adIndex';
    if (_dismissedAdIds.contains(adId)) return const SizedBox.shrink();

    if (adId.isNotEmpty && !_trackedAdImpressions.contains(adId)) {
      _trackedAdImpressions.add(adId);
      if (!adId.startsWith('official_')) {
        unawaited(ApiService.registerAdImpression(adId));
      }
    }

    final title = ad['title']?.toString() ?? '';
    final content =
        ad['content']?.toString() ?? ad['description']?.toString() ?? '';
    final imageUrl =
        ad['image_url']?.toString() ?? ad['media_url']?.toString() ?? '';
    final targetUrl = ad['target_url']?.toString() ?? '';

    final dynamic rawSponsor = ad['sponsor'];
    final dynamic rawUser = ad['user'];
    final sponsorMap = rawSponsor is Map<String, dynamic>
        ? rawSponsor
        : (rawUser is Map<String, dynamic> ? rawUser : <String, dynamic>{});

    final sponsorName = sponsorMap['name']?.toString() ??
        sponsorMap['full_name']?.toString() ??
        (rawSponsor is String ? rawSponsor : null) ??
        sponsorMap['username']?.toString() ??
        (title.isNotEmpty ? title : 'Kirux Ads');

    final sponsorHandle = sponsorMap['username']?.toString() ?? 'kirux';
    final avatarUrl = sponsorMap['avatar_url']?.toString() ??
        ad['avatar_url']?.toString();
    final isVerified = sponsorMap['is_verified'] == true ||
        ad['is_verified'] == true ||
        adId.startsWith('official_');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
            child: Row(
              children: [
                AdaptiveIcon(Icons.campaign_rounded, size: 14, color: colors.primary),
                const SizedBox(width: 5),
                Text(
                  'Promocionado',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => setState(() => _dismissedAdIds.add(adId)),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AdaptiveIcon(
                      Icons.close_rounded,
                      size: 16,
                      color: colors.subtext,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Row(
              children: [
                UserAvatar(
                  radius: 19,
                  imageUrl: avatarUrl,
                  username: sponsorHandle,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              sponsorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (isVerified) ...[
                            const SizedBox(width: 4),
                            AdaptiveIcon(Icons.verified_rounded,
                                size: 14, color: colors.primary),
                          ],
                        ],
                      ),
                      Text(
                        '@$sponsorHandle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (content.isNotEmpty || (title.isNotEmpty && title != sponsorName))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty && title != sponsorName) ...[
                    Text(
                      title,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (content.isNotEmpty)
                    Text(
                      content,
                      style: TextStyle(
                        color: colors.text.withValues(alpha: 0.9),
                        fontSize: 14,
                        height: 1.42,
                      ),
                    ),
                ],
              ),
            ),
          if (imageUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CachedNetworkImage(
                  imageUrl: UrlHelper.thumbnailUrl(
                    imageUrl,
                    width: (MediaQuery.of(context).size.width *
                            MediaQuery.of(context).devicePixelRatio)
                        .round()
                        .clamp(480, 1600)
                        .toInt(),
                  ),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  placeholder: (_, __) => Container(
                    height: 200,
                    color: colors.inputBg,
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(colors.primary),
                      ),
                    ),
                  ),
                  errorWidget: (_, __, ___) => Image.network(
                    UrlHelper.fixMediaUrl(imageUrl),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          if (targetUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: InkWell(
                onTap: () async {
                  if (adId.isNotEmpty && !adId.startsWith('official_')) {
                    unawaited(ApiService.registerAdClick(adId));
                  }
                  try {
                    final uri = Uri.parse(targetUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri);
                    }
                  } catch (_) {}
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          targetUrl
                              .replaceFirst(RegExp(r'^https?://(www\.)?'), '')
                              .split('/')
                              .first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.subtext,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        'Ver más',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      AdaptiveIcon(
                        Icons.arrow_outward_rounded,
                        size: 14,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAdsterraAdPost(AppColors colors, {int adIndex = 0}) {
    final adId = 'adsterra_slot_$adIndex';
    if (_dismissedAdIds.contains(adId)) return const SizedBox.shrink();

    final rawTargetUrl = _adsterraConfig?['banner_url']?.toString().trim() ??
        _adsterraConfig?['direct_link']?.toString().trim() ??
        '';
    final rawBannerImg =
        _adsterraConfig?['banner_image_url']?.toString().trim() ?? '';
    final rawBannerHtml =
        _adsterraConfig?['banner_html']?.toString().trim() ??
        _adsterraConfig?['banner_code']?.toString().trim() ??
        '';
    final enabled = _adsterraConfig?['enabled'] != false;

    final bool hasAdsterraFilled = enabled &&
        (rawTargetUrl.isNotEmpty ||
            rawBannerImg.isNotEmpty ||
            rawBannerHtml.isNotEmpty);

    if (!hasAdsterraFilled) {
      return _buildNativeAdPost(colors, adIndex: adIndex);
    }

    String targetUrl = rawTargetUrl;
    if (targetUrl.isEmpty && rawBannerHtml.isNotEmpty) {
      final match = RegExp(r'https?://[^\s"<>\x27]+').firstMatch(rawBannerHtml);
      if (match != null) targetUrl = match.group(0)!;
    }
    if (targetUrl.isEmpty) {
      targetUrl = 'https://www.highperformanceformat.com/9a8b7c6d5e4f3a2b1c0d9e8f';
    }

    String bannerImg = rawBannerImg;
    if (bannerImg.isEmpty && rawBannerHtml.isNotEmpty) {
      final match = RegExp(
        r'https?://[^\s"<>\x27]+\.(png|jpg|jpeg|webp|gif)',
        caseSensitive: false,
      ).firstMatch(rawBannerHtml);
      if (match != null) bannerImg = match.group(0)!;
    }
    if (bannerImg.isEmpty) {
      bannerImg = 'https://www.kirux.eu/media/adsterra-sponsored-banner.jpg';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
            child: Row(
              children: [
                AdaptiveIcon(Icons.public_rounded, size: 14, color: colors.primary),
                const SizedBox(width: 5),
                Text(
                  'Red Publicitaria · Adsterra',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => setState(() => _dismissedAdIds.add(adId)),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AdaptiveIcon(
                      Icons.close_rounded,
                      size: 16,
                      color: colors.subtext,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: AdaptiveIcon(
                    Icons.language_rounded,
                    color: colors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Red de Anuncios',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          AdaptiveIcon(Icons.verified_rounded,
                              size: 14, color: colors.primary),
                        ],
                      ),
                      Text(
                        '@adsterra_network',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Promoción Destacada de la Red',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Descubre las mejores ofertas y promociones de nuestra red publicitaria asociada.',
                  style: TextStyle(
                    color: colors.text.withValues(alpha: 0.9),
                    fontSize: 14,
                    height: 1.42,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const AdaptiveIcon(
                      Icons.stars_rounded,
                      color: Color(0xFFFBBF24),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pronto recibirás recompensas por ver anuncios aquí en el feed clicando estos posts.',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                try {
                  final uri = Uri.parse(targetUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                } catch (_) {}
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CachedNetworkImage(
                  imageUrl: bannerImg,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  placeholder: (_, __) => Container(
                    height: 180,
                    color: colors.inputBg,
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(colors.primary),
                      ),
                    ),
                  ),
                  errorWidget: (_, __, ___) => Image.network(
                    bannerImg,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, __, ___) => Container(
                      height: 140,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colors.primary.withValues(alpha: 0.18),
                            colors.cardElevated,
                            const Color(0xFF07140B),
                          ],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AdaptiveIcon(Icons.ads_click_rounded,
                              color: colors.primary, size: 24),
                          const SizedBox(width: 8),
                          Text('Toca para ver la oferta patrocinada',
                              style: TextStyle(
                                  color: colors.text,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: InkWell(
              onTap: () async {
                try {
                  final uri = Uri.parse(targetUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                } catch (_) {}
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    AdaptiveIcon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        targetUrl
                            .replaceFirst(RegExp(r'^https?://(www\.)?'), '')
                            .split('/')
                            .first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'Abrir Anuncio',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 4),
                    AdaptiveIcon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RefreshSpin extends StatelessWidget {
  final bool isLoading;
  final Widget child;

  const _RefreshSpin({required this.isLoading, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final perf = PerformanceService.instance;
    if (!perf.enableSpinAnimations) {
      return isLoading
          ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: colors.primary,
              ),
            )
          : child;
    }
    return AnimatedRotation(
      turns: isLoading ? 1 : 0,
      duration: perf.animNormal,
      child: isLoading
          ? CircularProgressIndicator(strokeWidth: 2.2, color: colors.primary)
          : child,
    );
  }
}
