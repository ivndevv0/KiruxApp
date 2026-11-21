import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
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
import '../../services/sync/background_sync_service.dart';

import '../../widgets/common/shimmer_loading.dart';
import '../system/maintenance_screen.dart';
import '../profile/profile_screen.dart';
import '../notifications/notifications_screen.dart';
import '../search/search_screen.dart';
import '../chat/dms_screen.dart';
import '../../services/system/update_service.dart';
import '../system/update_panel_screen.dart';
import '../../services/system/app_refresh_service.dart';
import '../../services/streak/activity_streak_service.dart';
import '../../widgets/effects/activity_streak_widget.dart';
import '../../widgets/dialogs/offline_minigame_dialog.dart';
import '../community/communities_screen.dart';
import '../../widgets/navigation/home_bottom_nav.dart';
import '../../utils/url_helper.dart';

export '../../widgets/post/post_card.dart';
export '../../widgets/post/comments_sheet.dart';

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
  static const int _feedPageSize = 20;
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
  final ScrollController _feedScrollCtrl = ScrollController();
  final TextEditingController _repostController = TextEditingController();
  bool _dismissedEmailNotice = false;
  List<Map<String, dynamic>> _activeAds = [];
  Timer? _maintenanceTimer;

  static const _filters = <Map<String, dynamic>>[
    {
      'label': 'Para Ti',
      'value': 'algoritmo',
      'icon': Icons.auto_awesome_rounded,
    },
    {
      'label': 'Siguiendo',
      'value': 'siguiendo',
      'icon': Icons.people_alt_rounded,
    },
    {
      'label': 'Recientes',
      'value': 'recientes',
      'icon': Icons.access_time_rounded,
    },
    {
      'label': 'Populares',
      'value': 'populares',
      'icon': Icons.trending_up_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();
    _modeTabCtrl = TabController(length: 2, vsync: this);
    _feedScrollCtrl.addListener(_onFeedScroll);
    ActivityStreakService.instance.init();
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

      _loadActiveAds().then((_) {
        if (mounted) {
          Future.delayed(const Duration(milliseconds: 600), () {
            if (mounted) _showStartupAd();
          });
        }
      });
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && !_startupAdShown) _showStartupAd();
      });
      unawaited(_loadFeed(refresh: true));
      unawaited(_showOfflineGameOnStartup());
      unawaited(_loadCurrentUser());
      unawaited(_checkEmailNoticeDismissed());

      _listenMaintenance();
      if (mounted) {
        _checkUpdateOnLaunch();
        UpdateService.listenRealtimeUpdates(context);
        BackgroundSyncService.instance.checkAndPromptIfNeeded(context);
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
            Icon(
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

  Future<void> _loadActiveAds() async {
    try {
      final ads = await ApiService.getActiveAds();
      if (mounted) setState(() => _activeAds = ads);
    } catch (_) {}
  }

  bool _startupAdShown = false;

  void _showStartupAd() {
    if (_startupAdShown || !mounted) return;
    _startupAdShown = true;

    final ad = _activeAds.isNotEmpty
        ? _activeAds.first
        : {
            'id': 'official_kirux_ads',
            'title': '¡Impulsa tu proyecto en Kirux Ads!',
            'content':
                'Llega a miles de usuarios activos en iOS y Android con publicidad nativa, transparente y sin algoritmos abusivos.',
            'image_url': 'https://ads.kirux.eu/media/ads-feed-native-3d.png',
            'target_url': 'https://ads.kirux.eu',
            'is_campaign': true,
          };

    final adId = ad['id']?.toString() ?? '';
    if (adId.isNotEmpty && adId != 'official_kirux_ads') {
      unawaited(ApiService.registerAdImpression(adId));
    }

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        final colors = AppColors.of(dialogCtx);
        final title = ad['title']?.toString() ?? 'Anuncio Patrocinado';
        final content = ad['content']?.toString() ??
            ad['description']?.toString() ??
            '';
        final imageUrl =
            ad['image_url']?.toString() ?? ad['media_url']?.toString() ?? '';
        final targetUrl = ad['target_url']?.toString() ?? '';

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.primary.withValues(alpha: 0.22),
                  const Color(0xFF07120B),
                  const Color(0xFF040B07),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.25),
                  blurRadius: 30,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.8),
                  blurRadius: 40,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: colors.primary.withValues(alpha: 0.4),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.campaign_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'PATROCINADO',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => Navigator.of(dialogCtx).pop(),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (imageUrl.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(
                          imageUrl: UrlHelper.thumbnailUrl(imageUrl, width: 900),
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            height: 180,
                            color: Colors.black26,
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (_, __, ___) => Image.network(
                            'https://ads.kirux.eu/media/ads-feed-native-3d.png',
                            height: 180,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (content.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            content,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: const Color(0xFF041208),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () async {
                                  Navigator.of(dialogCtx).pop();
                                  if (adId.isNotEmpty &&
                                      adId != 'official_kirux_ads') {
                                    unawaited(ApiService.registerAdClick(adId));
                                  }
                                  if (targetUrl.isNotEmpty) {
                                    try {
                                      final uri = Uri.parse(targetUrl);
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(uri);
                                      }
                                    } catch (_) {}
                                  }
                                },
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Ver Anuncio',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(Icons.arrow_outward_rounded, size: 16),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white60,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => Navigator.of(dialogCtx).pop(),
                              child: const Text(
                                'Cerrar',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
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
                  const Icon(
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
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        extendBody: true,
        // La barra inferior y el body deben quedar anclados aunque el sistema
        // reporte insets de teclado residuales ("teclados fantasmas" que deja
        // el modo immersiveSticky): evita que la BottomNav flote a media
        // pantalla. Los sheets modales y las pantallas hijas con teclado
        // (Dms, Profile, etc.) gestionan sus propios insets.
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
              onBackToHome: () => setState(() => _currentIndex == 0),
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
                child: const Icon(Icons.check, color: Colors.white, size: 16),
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
            backgroundColor: appBarBg,
            elevation: 0,
            surfaceTintColor: appBarBg,
            titleSpacing: 16,
            title: Row(
              children: [
                GestureDetector(
                  onTap: () => UpdateService.showVersionBottomSheet(context),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/favicon.png',
                      width: 30,
                      height: 30,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => UpdateService.showVersionBottomSheet(context),
                  child: Text(
                    'Kirux',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: colors.text,
                      fontSize: 20,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              if (_isOfflineMode)
                IconButton(
                  icon: Icon(
                    Icons.sports_esports_rounded,
                    color: colors.subtext,
                    size: 22,
                  ),
                  tooltip: 'Minijuego Offline',
                  onPressed: () => OfflineMinigameDialog.show(context),
                ),
              IconButton(
                icon: Icon(
                  Icons.search_rounded,
                  color: colors.subtext,
                  size: 22,
                ),
                tooltip: 'Buscar',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
              ),
              NotificationBadge(
                child: IconButton(
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: colors.subtext,
                    size: 22,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: appBarBg,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SizedBox(
                  height: 40,
                  child: TabBar(
                    controller: _modeTabCtrl,
                    labelColor: colors.text,
                    unselectedLabelColor: colors.subtext,
                    labelStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 12.5,
                    ),
                    indicator: UnderlineTabIndicator(
                      borderSide: BorderSide(
                        width: 2,
                        color: colors.isDark
                            ? colors.primaryLight
                            : colors.primaryDark,
                      ),
                    ),
                    indicatorSize: TabBarIndicatorSize.label,
                    indicatorPadding: EdgeInsets.zero,
                    dividerColor: Colors.transparent,
                    tabs: const [
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.public_rounded, size: 14),
                            SizedBox(width: 5),
                            Text('Público'),
                          ],
                        ),
                      ),
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.masks_rounded, size: 14),
                            SizedBox(width: 5),
                            Text('Anónimos'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Filter chips row
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
              child: Row(
                children: [
                  const ActivityStreakWidget(compact: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _filters.map((f) {
                          final val = f['value'] as String;
                          final label = f['label'] as String;
                          final isSel = _currentFilter == val;
                          final chipForeground = isSel
                              ? colors.onPrimary
                              : colors.subtext;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Semantics(
                              button: true,
                              selected: isSel,
                              label: label,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () async {
                                    if (_currentFilter == val) return;
                                    setState(() => _currentFilter = val);
                                    final cached =
                                        await ApiService.getCachedFeed(
                                          mode: _currentMode,
                                          filter: val,
                                        );
                                    if (mounted &&
                                        cached.isNotEmpty &&
                                        _posts.isEmpty) {
                                      setState(() {
                                        _posts = cached;
                                        _loadedFeedPostIds
                                          ..clear()
                                          ..addAll(
                                            cached.map((post) => post.id),
                                          );
                                      });
                                    }
                                    _loadFeed(refresh: true);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    constraints: const BoxConstraints(
                                      minHeight: 44,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSel
                                          ? colors.primary
                                          : colors.card.withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isSel
                                            ? colors.primary
                                            : colors.border.withValues(
                                                alpha: 0.7,
                                              ),
                                        width: isSel ? 1.2 : 1,
                                      ),
                                      boxShadow: isSel
                                          ? [
                                              BoxShadow(
                                                color: colors.primary
                                                    .withValues(alpha: 0.16),
                                                blurRadius: 10,
                                                offset: const Offset(0, 3),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          f['icon'] as IconData,
                                          size: 15,
                                          color: chipForeground,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: isSel
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: chipForeground,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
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
                      width: 44,
                      height: 44,
                    ),
                    icon: _RefreshSpin(
                      isLoading: _isLoading,
                      child: Icon(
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

          if (_activeAds.isNotEmpty)
            SliverToBoxAdapter(child: _buildActiveAdsBanner(colors)),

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
                      child: const Icon(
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
                      icon: const Icon(Icons.sports_esports_rounded, size: 15),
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
                                  : const Icon(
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
                                  icon: const Icon(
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
                return RepaintBoundary(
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
                  child: Icon(emptyIcon, size: 34, color: colors.primary),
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
                        icon: const Icon(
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
                        icon: const Icon(Icons.add_rounded, size: 19),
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
                      icon: Icon(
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
                child: Icon(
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
                icon: Icon(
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
                icon: const Icon(Icons.add_rounded, size: 16),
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
                      child: Icon(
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
                    prefixIcon: Icon(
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

  Widget _buildActiveAdsBanner(AppColors colors) {
    if (_activeAds.isEmpty) return const SizedBox.shrink();
    final ad = _activeAds.first;
    final isCampaign = ad['is_campaign'] == true || ad['sponsor'] != null;
    final title = ad['title']?.toString() ?? (isCampaign ? 'Anuncio Patrocinado' : 'Anuncio Oficial');
    final content =
        ad['content']?.toString() ?? ad['description']?.toString() ?? '';
    final imageUrl = ad['image_url']?.toString() ?? ad['media_url']?.toString();
    final targetUrl = ad['target_url']?.toString();

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primary.withValues(alpha: 0.18), colors.cardElevated],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.campaign_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      isCampaign ? 'PATROCINADO' : 'OFICIAL',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => setState(() => _activeAds.removeAt(0)),
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colors.subtext,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          if (content.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              content,
              style: TextStyle(
                color: colors.subtext,
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ],
          if (imageUrl != null && imageUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: UrlHelper.thumbnailUrl(
                  imageUrl,
                  width:
                      (MediaQuery.of(context).size.width *
                              MediaQuery.of(context).devicePixelRatio)
                          .round()
                          .clamp(480, 1200)
                          .toInt(),
                ),
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                memCacheWidth:
                    (MediaQuery.of(context).size.width *
                            MediaQuery.of(context).devicePixelRatio)
                        .round()
                        .clamp(480, 1200)
                        .toInt(),
                placeholder: (_, __) =>
                    Container(height: 140, color: colors.inputBg),
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (targetUrl != null && targetUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                try {
                  final uri = Uri.parse(targetUrl);
                  if (await canLaunchUrl(uri)) await launchUrl(uri);
                } catch (_) {}
              },
              child: Text(
                'Más información ↗',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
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
