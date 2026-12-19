import '../../widgets/profile/profile_sections_scroller.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/api/clips_api.dart';
import '../../services/api/emeralds_api.dart';
import '../../services/media/clip_upload_service.dart';
import '../../widgets/common/kirux_options_sheet.dart';
import '../../models/user/user_model.dart';
import '../../models/post/clip_model.dart';
import '../../models/post/post_model.dart';
import '../clips/clips_screen.dart';
import '../../models/badges/badge_model.dart';
import '../../widgets/common/badge_icon.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart' show PostCard, HomeScreen;
import '../admin/admin_screen.dart';
import 'bookmarks_screen.dart';
import 'edit_profile_screen.dart';
import 'badges_screen.dart';
import '../../widgets/sheets/account_switcher_sheet.dart';
import '../../services/system/app_refresh_service.dart';
import '../../utils/url_helper.dart';
import '../../widgets/dialogs/profile_media_cropper_dialog.dart';
import '../chat/chat_screen.dart';
import '../search/search_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  final String? initialUsername;
  final bool isMainTab;
  final VoidCallback? onBackToHome;

  const ProfileScreen({
    super.key,
    this.userId,
    this.initialUsername,
    this.isMainTab = false,
    this.onBackToHome,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _user;
  List<BadgeModel> _userBadges = const [];
  Map<String, dynamic> _emeraldProfile = const <String, dynamic>{};
  int _badgeLoadGeneration = 0;
  List<PostModel> _posts = [];
  List<ClipModel> _userClips = [];
  bool _clipsLoading = false;
  int _clipsLoadGeneration = 0;
  int _lastClipUploadCounter = 0;
  final Set<String> _likingPostIds = <String>{};
  bool _postsLoading = false;
  String? _postsLoadError;
  int _profileLoadGeneration = 0;
  int _postsLoadGeneration = 0;
  bool _postsHasMore = true;
  String? _postsBefore;
  String? _postsBeforeId;
  int _postsOffset = 0;
  final ScrollController _profileScrollController = ScrollController();
  final GlobalKey _profilePostsSectionKey = GlobalKey();
  int _postsRevision = 0;
  int _displayedPostsRevision = -1;
  String? _displayedPostsFilter;
  List<PostModel> _displayedPostsCache = const [];
  bool _isLoading = true;
  bool _isFollowing = false;
  bool _isRequested = false;
  bool _isTogglingFollow = false;
  bool _isAdmin = false;
  bool _isUploadingBanner = false;
  bool _isUploadingAvatar = false;
  bool _isStartingChat = false;
  bool _isBlocked = false;
  Color _avatarRingColor = const Color(0xFF00C853);

  String get _refreshKey =>
      'profile_${widget.userId ?? widget.initialUsername ?? "current"}';

  @override
  void initState() {
    super.initState();
    _lastClipUploadCounter = ClipUploadService.instance.completedCounter;
    ClipUploadService.instance.addListener(_onClipUploadChanged);
    _profileScrollController.addListener(_onProfileScroll);
    _load();
    AppRefreshService.instance.registerListener(_refreshKey, () async {
      if (mounted) await _load(silent: true);
    });
  }

  void _onClipUploadChanged() {
    final c = ClipUploadService.instance.completedCounter;
    if (c != _lastClipUploadCounter) {
      _lastClipUploadCounter = c;
      if (mounted && _user != null) {
        unawaited(_loadUserClips(_user!.id));
      }
    }
  }

  @override
  void dispose() {
    ClipUploadService.instance.removeListener(_onClipUploadChanged);
    AppRefreshService.instance.unregisterListener(_refreshKey);
    _profileScrollController
      ..removeListener(_onProfileScroll)
      ..dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId ||
        widget.initialUsername != oldWidget.initialUsername) {
      _profileLoadGeneration++;
      _postsLoadGeneration++;
      AppRefreshService.instance.unregisterListener(
        'profile_${oldWidget.userId ?? oldWidget.initialUsername ?? "current"}',
      );
      _user = null;
      _userBadges = const [];
      _emeraldProfile = const <String, dynamic>{};
      _badgeLoadGeneration++;
      _posts = [];
      _userClips = [];
      _clipsLoading = false;
      _clipsLoadGeneration++;
      _postsLoading = false;
      _postsLoadError = null;
      _postsHasMore = true;
      _postsBefore = null;
      _postsBeforeId = null;
      _postsOffset = 0;
      _postsRevision++;
      _displayedPostsRevision = -1;
      _displayedPostsCache = const [];
      _isLoading = true;
      _load();
      AppRefreshService.instance.registerListener(_refreshKey, () async {
        if (mounted) await _load(silent: true);
      });
    }
  }

  Future<void> _load({bool silent = false}) async {
    final generation = ++_profileLoadGeneration;
    if (!silent && _user == null && mounted && !_isLoading) {
      setState(() => _isLoading = true);
    }
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final currentId = auth.currentUserId;
      final UserModel? fetchedUser;
      if (widget.userId != null) {
        fetchedUser = await ApiService.getProfile(
          widget.userId!,
          viewerId: currentId,
        );
      } else if (widget.initialUsername != null) {
        fetchedUser = await ApiService.getProfileByUsername(
          widget.initialUsername!,
        );
      } else if (currentId != null) {
        fetchedUser = await ApiService.getProfile(
          currentId,
          viewerId: currentId,
        );
      } else {
        fetchedUser = null;
      }
      if (!mounted || generation != _profileLoadGeneration) return;
      final ringPrefs = await SharedPreferences.getInstance();
      if (!mounted || generation != _profileLoadGeneration) return;
      setState(() {
        _user = fetchedUser;
        _avatarRingColor = _parseRingColor(fetchedUser?.avatarRingColor) ??
            _parseRingColor(
              ringPrefs.getString('avatar_ring_color_${fetchedUser?.id ?? ''}'),
            ) ??
            const Color(0xFF00C853);
        _isFollowing = fetchedUser?.isFollowing ?? false;
      _isRequested = fetchedUser?.isRequested ?? false;
        _isBlocked = fetchedUser?.isBlockedByMe ?? false;
        _isAdmin = fetchedUser?.isAdmin ?? false;
        _isLoading = false;
      });
      if (fetchedUser != null) {
        _loadUserBadges(fetchedUser.id, isOwn: fetchedUser.id == currentId);
        _loadEmeraldProfile(fetchedUser.id, generation);
        unawaited(_loadUserClips(fetchedUser.id));
      } else {
        _userBadges = const [];
        _emeraldProfile = const <String, dynamic>{};
        _userClips = [];
      }
      if (fetchedUser != null && mounted) await _loadPosts();
    } catch (e) {
      debugPrint('Profile error: $e');
      if (mounted && generation == _profileLoadGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadUserClips(String userId) async {
    final generation = ++_clipsLoadGeneration;
    if (mounted) setState(() => _clipsLoading = true);
    try {
      final page = await ClipsApi.feed(userId: userId, limit: 30);
      if (!mounted ||
          generation != _clipsLoadGeneration ||
          _user?.id != userId) {
        return;
      }
      setState(() {
        _userClips = page.clips;
        _postsRevision++;
      });
    } catch (e) {
      debugPrint('Profile clips error: $e');
    } finally {
      if (mounted &&
          generation == _clipsLoadGeneration &&
          _user?.id == userId) {
        setState(() => _clipsLoading = false);
      }
    }
  }

  Future<void> _loadEmeraldProfile(String userId, int generation) async {
    try {
      final data = await EmeraldsApi.getProfile(userId);
      if (!mounted || generation != _profileLoadGeneration) return;
      setState(() => _emeraldProfile = data);
    } catch (e) {
      debugPrint('Emerald profile load error: $e');
    }
  }

  Color? _parseEmeraldHex(dynamic raw) {
    final value = raw?.toString().trim() ?? '';
    if (value.isEmpty) return null;
    final clean = value.replaceFirst('#', '');
    final parsed = int.tryParse(clean, radix: 16);
    if (parsed == null) return null;
    return clean.length == 6 ? Color(0xFF000000 | parsed) : Color(parsed);
  }

  String _emeraldStickerEmoji(Map<String, dynamic> sticker) {
    final direct = sticker['emoji']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final meta = sticker['metadata'] is Map
        ? Map<String, dynamic>.from(sticker['metadata'] as Map)
        : const <String, dynamic>{};
    final metaEmoji = meta['emoji']?.toString().trim();
    if (metaEmoji != null && metaEmoji.isNotEmpty) return metaEmoji;
    final item = sticker['item'] is Map
        ? Map<String, dynamic>.from(sticker['item'] as Map)
        : const <String, dynamic>{};
    final itemMeta = item['metadata'] is Map
        ? Map<String, dynamic>.from(item['metadata'] as Map)
        : const <String, dynamic>{};
    final itemEmoji =
        (itemMeta['emoji'] ?? item['icon'] ?? sticker['icon'])?.toString().trim();
    if (itemEmoji != null && itemEmoji.isNotEmpty) return itemEmoji;
    return '✦';
  }

  Future<void> _loadUserBadges(String userId, {required bool isOwn}) async {
    final generation = ++_badgeLoadGeneration;
    try {
      final badges = isOwn
          ? await ApiService.getBadgeCollection()
          : await ApiService.getUserBadges(userId);
      if (!mounted ||
          generation != _badgeLoadGeneration ||
          _user?.id != userId) {
        return;
      }
      setState(
        () => _userBadges = badges.where((badge) => badge.owned).toList(),
      );
    } catch (_) {
      if (mounted && generation == _badgeLoadGeneration) {
        setState(() => _userBadges = const []);
      }
    }
  }

  Color? _parseRingColor(String? value) {
    if (value == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return null;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
  }

  Future<void> _showAvatarRingPicker() async {
    final user = _user;
    if (user == null) return;
    final palette = AppColors.of(context);
    const options = <MapEntry<String, Color?>>[
      MapEntry('Automático · Verde Kirux', null),
      MapEntry('Verde', Color(0xFF00C853)),
      MapEntry('Azul', Color(0xFF2196F3)),
      MapEntry('Morado', Color(0xFFAB47BC)),
      MapEntry('Rosa', Color(0xFFEC407A)),
      MapEntry('Naranja', Color(0xFFFF8A00)),
      MapEntry('Blanco', Color(0xFFE8EDF4)),
    ];
    final selected = await showModalBottomSheet<Color?>(
      context: context,
      backgroundColor: palette.cardElevated,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Color del aro',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Personaliza el borde de tu foto de perfil.',
                style: TextStyle(color: palette.subtext),
              ),
              const SizedBox(height: 14),
              ...options.map(
                (option) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: option.value ?? const Color(0xFF00C853),
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.border),
                    ),
                  ),
                  title: Text(
                    option.key,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing:
                      ((option.value ?? const Color(0xFF00C853)).toARGB32() ==
                              _avatarRingColor.toARGB32())
                          ? AdaptiveIcon(Icons.check_rounded, color: palette.primary)
                          : null,
                  onTap: () => Navigator.pop(
                    ctx,
                    option.value ?? const Color(0xFF00C853),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final hex =
        '#${selected.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    final ringPrefs = await SharedPreferences.getInstance();
    await ringPrefs.setString('avatar_ring_color_${user.id}', hex);
    if (mounted) {
      setState(() {
        _avatarRingColor = selected;
        _user = user.copyWith(avatarRingColor: hex);
      });
    }
    try {
      await ApiService.updateProfile(
        fullName: user.fullName,
        username: user.username,
        avatarRingColor: hex,
      );
    } catch (_) {
    }
  }

  void _onProfileScroll() {
    if (_profileScrollController.hasClients &&
        _profileScrollController.position.extentAfter < 800) {
      _loadPosts(loadMore: true);
    }
  }

  Future<void> _loadPosts({bool loadMore = false}) async {
    final requestedUserId = _user?.id;
    if (requestedUserId == null ||
        (loadMore && (_postsLoading || !_postsHasMore))) {
      return;
    }
    final generation = ++_postsLoadGeneration;
    if (mounted) {
      setState(() {
        _postsLoading = true;
        _postsLoadError = null;
        if (!loadMore) {
          _postsBefore = null;
          _postsBeforeId = null;
          _postsOffset = 0;
          _postsHasMore = true;
        }
      });
    }
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final currentId = auth.currentUserId;
      final page = await ApiService.getUserPosts(
        requestedUserId,
        viewerId: currentId,
        limit: 30,
        offset: _postsOffset,
        before: loadMore ? _postsBefore : null,
        beforeId: loadMore ? _postsBeforeId : null,
      );
      final posts = page.posts;
      if (!mounted ||
          generation != _postsLoadGeneration ||
          _user?.id != requestedUserId) {
        return;
      }
      setState(() {
        _postsLoadError = null;
        if (loadMore) {
          final knownIds = _posts.map((post) => post.id).toSet();
          _posts.addAll(posts.where((post) => knownIds.add(post.id)));
        } else {
          _posts = posts;
        }
        _postsBefore = page.before;
        _postsBeforeId = page.beforeId;
        _postsOffset = page.nextOffset ?? _postsOffset;
        _postsHasMore = page.hasMore && posts.isNotEmpty;
        _postsRevision++;
      });
    } catch (e) {
      if (generation == _postsLoadGeneration) {
        debugPrint('Profile posts error: $e');
        if (mounted) {
          setState(
            () => _postsLoadError = 'No se pudieron cargar las publicaciones.',
          );
        }
      }
    } finally {
      if (mounted &&
          generation == _postsLoadGeneration &&
          _user?.id == requestedUserId) {
        setState(() => _postsLoading = false);
      }
    }
  }

  Future<void> _toggleProfilePostLike(PostModel post) async {
    if (!_likingPostIds.add(post.id)) return;
    final index = _posts.indexWhere((item) => item.id == post.id);
    if (index < 0) {
      _likingPostIds.remove(post.id);
      return;
    }

    final original = _posts[index];
    final requestedState = !original.userHasLiked;
    setState(() {
      _posts[index] = original.copyWith(
        userHasLiked: requestedState,
        likeCount: (original.likeCount + (requestedState ? 1 : -1))
            .clamp(0, 0x7fffffff)
            .toInt(),
      );
      _postsRevision++;
    });

    try {
      final serverState = await ApiService.toggleLike(post.id);
      if (!mounted) return;
      final currentIndex = _posts.indexWhere((item) => item.id == post.id);
      if (currentIndex >= 0 && serverState != requestedState) {
        final current = _posts[currentIndex];
        setState(() {
          _posts[currentIndex] = current.copyWith(
            userHasLiked: serverState,
            likeCount: (current.likeCount + (serverState ? 1 : -1))
                .clamp(0, 0x7fffffff)
                .toInt(),
          );
          _postsRevision++;
        });
      }
    } catch (error) {
      if (mounted) {
        final currentIndex = _posts.indexWhere((item) => item.id == post.id);
        if (currentIndex >= 0) {
          setState(() {
            _posts[currentIndex] = original;
            _postsRevision++;
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      _likingPostIds.remove(post.id);
    }
  }

  String _profileFilter = 'todos';

  List<PostModel> _getDisplayedPosts() {
    if (_displayedPostsRevision == _postsRevision &&
        _displayedPostsFilter == _profileFilter) {
      return _displayedPostsCache;
    }
    final clipIds = _userClips.map((c) => c.id).toSet();
    final displayed = _posts
        .where((post) => !clipIds.contains(post.id))
        .toList();
    if (_profileFilter == 'respuestas') {
      displayed.removeWhere((post) => !post.isRepost);
    } else {
      displayed.removeWhere((post) => post.isRepost);
    }
    if (_profileFilter == 'multimedia') {
      displayed.removeWhere(
        (post) =>
            post.imageUrls.isEmpty &&
            (post.imageUrl == null || post.imageUrl!.isEmpty) &&
            (post.videoUrl == null || post.videoUrl!.isEmpty) &&
            (post.stickerUrl == null || post.stickerUrl!.isEmpty),
      );
    }
    displayed.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      if (_profileFilter == 'virales') {
        final byLikes = b.likeCount.compareTo(a.likeCount);
        if (byLikes != 0) return byLikes;
      }
      final byDate = b.createdAt.compareTo(a.createdAt);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    _displayedPostsCache = displayed;
    _displayedPostsRevision = _postsRevision;
    _displayedPostsFilter = _profileFilter;
    return displayed;
  }

  Future<void> _editProfile() async {
    if (_user == null) return;
    final res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: _user!)),
    );
    if (res == true && mounted) await _load();
  }

  Widget _buildProfileBio(String bio, Color color, Color linkColor) {
    final spans = <TextSpan>[];
    final linkPattern = RegExp(r'https?://[^\\s]+', caseSensitive: false);
    var cursor = 0;
    for (final match in linkPattern.allMatches(bio)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: bio.substring(cursor, match.start)));
      }
      final rawUrl = match.group(0)!;
      final trailing =
          RegExp(r'[).,!?:;]+$').firstMatch(rawUrl)?.group(0) ?? '';
      final url = trailing.isEmpty
          ? rawUrl
          : rawUrl.substring(0, rawUrl.length - trailing.length);
      spans.add(
        TextSpan(
          text: url,
          style: TextStyle(
            color: linkColor,
            decoration: TextDecoration.underline,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      );
      if (trailing.isNotEmpty) spans.add(TextSpan(text: trailing));
      cursor = match.end;
    }
    if (cursor < bio.length) spans.add(TextSpan(text: bio.substring(cursor)));
    return RichText(
      text: TextSpan(
        style: TextStyle(color: color, height: 1.35, fontSize: 13.5),
        children: spans,
      ),
    );
  }

  Widget _profileFilterChip(
    String value,
    String label,
    IconData icon,
    AppColors colors, {
    VoidCallback? onTap,
  }) {
    final selected = _profileFilter == value;
    return Semantics(
      button: true,
      selected: onTap == null ? selected : null,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap ??
              () {
                if (_profileFilter != value) {
                  setState(() => _profileFilter = value);
                }
              },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? colors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveIcon(
                  icon,
                  size: 16,
                  color: selected ? colors.text : colors.subtext,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? colors.text : colors.subtext,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openBookmarks() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BookmarksScreen()),
    );
  }

  void _openFollowers() {
    if (_user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FollowListScreen(
          userId: _user!.id,
          type: 'followers',
          title: 'Seguidores',
        ),
      ),
    );
  }

  void _openFollowing() {
    if (_user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FollowListScreen(
          userId: _user!.id,
          type: 'following',
          title: 'Siguiendo',
        ),
      ),
    );
  }

  void _scrollToProfilePosts() {
    if (_profileFilter != 'todos') {
      setState(() => _profileFilter = 'todos');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _profilePostsSectionKey.currentContext;
      if (target != null && mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          alignment: 0.05,
        );
      }
    });
  }

  Future<void> _toggleFollow() async {
    if (_user == null || _isTogglingFollow) return;
    final wasRequested = _isRequested;
    setState(() => _isTogglingFollow = true);
    try {
      final res = await ApiService.toggleFollow(_user!.id);
      final nowFollowing = res['following'] == true;
      final nowRequested = res['requested'] == true;
      if (mounted) {
        setState(() {
          _isFollowing = nowFollowing;
          _isRequested = nowRequested;
        });
        if (nowRequested) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Solicitud de seguimiento enviada'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else if (wasRequested && !nowRequested && !nowFollowing) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Solicitud cancelada'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _isTogglingFollow = false);
    }
  }

  Future<void> _toggleBlockUser() async {
    if (_user == null) return;
    final targetId = _user!.id;
    final isBlocking = !_isBlocked;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isBlocking
              ? 'Bloquear a @${_user!.username}?'
              : 'Desbloquear a @${_user!.username}?',
        ),
        content: Text(
          isBlocking
              ? 'No podr\\u00e0 enviarte mensajes directos ni ver tus publicaciones. Si se siguen, dejar\\u00e9n de seguirse mutuamente.'
              : 'Podr\\u00e0 volver a interactuar contigo y enviarte mensajes directos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor:
                  isBlocking ? Colors.redAccent : Colors.greenAccent,
            ),
            child: Text(isBlocking ? 'Bloquear' : 'Desbloquear'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = isBlocking
          ? await ApiService.blockUser(targetId)
          : await ApiService.unblockUser(targetId);
      if (success && mounted) {
        setState(() {
          _isBlocked = isBlocking;
          if (isBlocking) _isFollowing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isBlocking ? 'Usuario bloqueado' : 'Usuario desbloqueado',
            ),
            backgroundColor: isBlocking ? Colors.redAccent : Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _pickBanner({ImageSource source = ImageSource.gallery}) async {
    if (_user == null) return;
    final auth = Provider.of<AuthService>(context, listen: false);
    final currentId = auth.currentUserId;
    final isOwn = currentId != null && _user?.id == currentId;
    if (!isOwn) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 1400,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final cropped = await ProfileMediaCropperDialog.show(
      context,
      imageBytes: bytes,
      isAvatar: false,
    );
    if (cropped == null || !mounted || auth.currentUserId != currentId) return;
    setState(() => _isUploadingBanner = true);
    try {
      final url = await ApiService.uploadBanner(cropped, throwOnError: true);
      if (url != null && mounted && auth.currentUserId == currentId) {
        await ApiService.updateProfile(
          fullName: _user?.fullName ?? '',
          username: _user?.username ?? '',
          bannerUrl: url,
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  AdaptiveIcon(
                    Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text('Banner actualizado con \\u00c9xito'),
                ],
              ),
              backgroundColor: AppTheme.primaryColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar banner: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingBanner = false);
    }
  }

  Future<void> _removeBanner() async {
    if (_user == null) return;
    setState(() => _isUploadingBanner = true);
    try {
      await ApiService.updateProfile(
        fullName: _user?.fullName ?? '',
        username: _user?.username ?? '',
        bannerUrl: '',
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                AdaptiveIcon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Banner actualizado con \\u00c9xito'),
              ],
            ),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar banner: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingBanner = false);
    }
  }

  Future<void> _openDirectMessage() async {
    if (_user == null || _isStartingChat) return;
    final myUid = await AuthService.getCurrentUserId();
    if (myUid == null || myUid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Inicia sesión para enviar mensajes')),
        );
      }
      return;
    }
    setState(() => _isStartingChat = true);
    try {
      final conv = await ApiService.startConversation(_user!.id, myUid);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ChatScreen(conversation: conv)),
        );
      }
    } catch (e) {
      if (mounted) {
        final err = e.toString().replaceAll('Exception: ', '').trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err.isNotEmpty ? err : 'No se pudo iniciar la conversación',
            ),
            backgroundColor: AppColors.of(context).error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isStartingChat = false);
    }
  }

  Future<void> _pickAvatar({ImageSource source = ImageSource.gallery}) async {
    if (_user == null) return;
    final auth = Provider.of<AuthService>(context, listen: false);
    final currentId = auth.currentUserId;
    final isOwn = currentId != null && _user?.id == currentId;
    if (!isOwn) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 800,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final cropped = await ProfileMediaCropperDialog.show(
      context,
      imageBytes: bytes,
      isAvatar: true,
    );
    if (cropped == null || !mounted || auth.currentUserId != currentId) return;
    setState(() => _isUploadingAvatar = true);
    try {
      final url = await ApiService.uploadAvatar(cropped, throwOnError: true);
      if (url != null && mounted && auth.currentUserId == currentId) {
        await ApiService.updateProfile(
          fullName: _user?.fullName ?? '',
          username: _user?.username ?? '',
          avatarUrl: url,
        );
        await auth.refreshProfile();
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  AdaptiveIcon(
                    Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text('Foto de perfil actualizada con éxito'),
                ],
              ),
              backgroundColor: AppTheme.primaryColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar avatar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Widget _buildBannerFallback(AppColors colors) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.primary, colors.primary.withValues(alpha: 0.45)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      );

  Widget _buildProfileLoadingSkeleton(AppColors colors) {
    Widget block(double width, double height, {double radius = 10}) =>
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.border.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return Semantics(
      label: 'Cargando perfil',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                block(double.infinity, 136, radius: 0),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Transform.translate(
                        offset: const Offset(0, -18),
                        child: Row(
                          children: [
                            block(78, 78, radius: 39),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                block(142, 18),
                                const SizedBox(height: 9),
                                block(90, 13),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          block(104, 28, radius: 14),
                          const SizedBox(width: 8),
                          block(88, 28, radius: 14),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(child: block(double.infinity, 56)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      block(double.infinity, 44, radius: 14),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 2; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.border.withValues(alpha: 0.6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  block(126, 14),
                  const SizedBox(height: 14),
                  block(double.infinity, 13),
                  const SizedBox(height: 8),
                  block(210, 13),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard({
    required AppColors colors,
    required Color cardBg,
    required Color textColor,
    required Color subtextColor,
    required bool isOwn,
    required bool isAdmin,
    required bool isLocked,
  }) {
    final user = _user!;
    final bannerUrl = user.bannerUrl;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScaler = MediaQuery.textScalerOf(context);
    final bannerHeight = (screenWidth * 0.44).clamp(156.0, 200.0).toDouble();
    final avatarSize = screenWidth < 370 ? 76.0 : 84.0;
    final avatarNameGap = screenWidth < 370 ? 12.0 : 14.0;
    final titleFontSize = (screenWidth * 0.056).clamp(19.0, 23.0).toDouble();
    final notchHeight = (avatarSize * 0.66).roundToDouble();
    final earnedBadges = _userBadges.where((badge) => badge.owned).toList();
    final equippedBadges =
        earnedBadges.where((badge) => badge.equipped).toList();
    final equippedBadgeId = user.equippedBadgeId;
    final visibleBadges = equippedBadges.isNotEmpty
        ? equippedBadges
        : (equippedBadgeId != null
            ? earnedBadges
                .where((badge) => badge.id == equippedBadgeId)
                .toList()
            : const <BadgeModel>[]);

    return Card(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.border),
      ),
      elevation: 0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : (screenWidth - 32).clamp(280.0, 1200.0).toDouble();

          final equipped = _emeraldProfile['equipped'] is Map
              ? Map<String, dynamic>.from(_emeraldProfile['equipped'] as Map)
              : _emeraldProfile;
          final eqFrame = equipped['frame'] is Map
              ? Map<String, dynamic>.from(equipped['frame'] as Map)
              : null;
          final eqTheme = equipped['theme'] is Map
              ? Map<String, dynamic>.from(equipped['theme'] as Map)
              : null;
          final eqEffect = equipped['effect'] is Map
              ? Map<String, dynamic>.from(equipped['effect'] as Map)
              : null;
          final eqFont = equipped['font'] is Map
              ? Map<String, dynamic>.from(equipped['font'] as Map)
              : null;
          final eqStickers = equipped['stickers'] is List
              ? (equipped['stickers'] as List)
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
              : const <Map<String, dynamic>>[];

          final eqFontMeta = eqFont?['metadata'] is Map
              ? Map<String, dynamic>.from(eqFont!['metadata'] as Map)
              : const <String, dynamic>{};
          final equippedFontFamily =
              eqFontMeta['fontFamily']?.toString().trim();

          final eqFrameMeta = eqFrame?['metadata'] is Map
              ? Map<String, dynamic>.from(eqFrame!['metadata'] as Map)
              : const <String, dynamic>{};
          final eqFrameColorsRaw = eqFrameMeta['colors'] is List
              ? (eqFrameMeta['colors'] as List)
              : const [];
          final eqFrameColors = eqFrameColorsRaw
              .map((c) => _parseEmeraldHex(c))
              .whereType<Color>()
              .toList();
          final effectiveAvatarRingColor =
              eqFrameColors.isNotEmpty ? eqFrameColors.first : _avatarRingColor;

          final eqThemeMeta = eqTheme?['metadata'] is Map
              ? Map<String, dynamic>.from(eqTheme!['metadata'] as Map)
              : const <String, dynamic>{};
          final eqThemeColorsRaw = eqThemeMeta['colors'] is List
              ? (eqThemeMeta['colors'] as List)
              : const [];
          final eqThemeColors = eqThemeColorsRaw
              .map((c) => _parseEmeraldHex(c))
              .whereType<Color>()
              .toList();

          final nameStyle = TextStyle(
            fontFamily: (equippedFontFamily != null &&
                    equippedFontFamily.isNotEmpty)
                ? equippedFontFamily
                : null,
            fontSize: titleFontSize,
            fontWeight: FontWeight.w900,
            color: textColor,
            letterSpacing: -0.3,
            height: 1.15,
          );
          final usernameStyle = TextStyle(
            color: subtextColor.withValues(alpha: 0.85),
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.2,
          );

          final textDirection = Directionality.of(context);
          final namePainter = TextPainter(
            text: TextSpan(text: user.fullName, style: nameStyle),
            maxLines: 1,
            textDirection: textDirection,
            textScaler: textScaler,
          )..layout();
          final usernamePainter = TextPainter(
            text: TextSpan(text: '@${user.username}', style: usernameStyle),
            maxLines: 1,
            textDirection: textDirection,
            textScaler: textScaler,
          )..layout();

          final inlineIconsWidth =
              (user.staffRole == StaffRole.owner ? 26.0 : 0.0) +
                  (user.isVerified ? 26.0 : 0.0);
          final desiredTextWidth = math.max(
            namePainter.width + inlineIconsWidth,
            usernamePainter.width,
          );
          final rawNotchWidth =
              16.0 + avatarSize + avatarNameGap + desiredTextWidth + 16.0;
          final minNotchWidth = cardWidth * 0.62;
          final maxNotchWidth = math.min(
            cardWidth * 0.72,
            cardWidth - (isOwn ? 76.0 : 64.0),
          );
          final effectiveMaxNotch = math.max(minNotchWidth, maxNotchWidth);
          final notchWidth =
              rawNotchWidth.clamp(minNotchWidth, effectiveMaxNotch).toDouble();

          const notchTopInset = 8.0;
          final textBlockHeight =
              4.0 + namePainter.height + 2.0 + usernamePainter.height;
          final headerRowHeight = math.max(avatarSize, textBlockHeight);
          final avatarTop = bannerHeight - notchHeight + notchTopInset;
          final headerStackHeight = math.max(
            bannerHeight,
            avatarTop + headerRowHeight,
          );
          final cutoutContentWidth = math.max(
            avatarSize + avatarNameGap + 48.0,
            notchWidth - 26.0,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: headerStackHeight,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: bannerHeight,
                      child: ClipPath(
                        clipper: _ProfileBannerNotchClipper(
                          notchWidth: notchWidth,
                          notchHeight: notchHeight,
                          cornerRadius: 12.0,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (bannerUrl != null && bannerUrl.isNotEmpty)
                              CachedNetworkImage(
                                imageUrl: UrlHelper.thumbnailUrl(
                                  bannerUrl,
                                  width: (MediaQuery.of(context).size.width *
                                          MediaQuery.of(context)
                                              .devicePixelRatio)
                                      .round()
                                      .clamp(640, 1600)
                                      .toInt(),
                                ),
                                memCacheWidth:
                                    (MediaQuery.of(context).size.width *
                                            MediaQuery.of(context)
                                                .devicePixelRatio)
                                        .round()
                                        .clamp(640, 1600)
                                        .toInt(),
                                fit: BoxFit.cover,
                                placeholder: (_, __) =>
                                    _buildBannerFallback(colors),
                                errorWidget: (_, __, ___) =>
                                    _buildBannerFallback(colors),
                              )
                            else if (eqThemeColors.isNotEmpty)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: eqThemeColors.length > 1
                                        ? eqThemeColors
                                        : [
                                            eqThemeColors.first,
                                            eqThemeColors.first
                                                .withValues(alpha: 0.45),
                                          ],
                                  ),
                                ),
                              )
                            else
                              Image.asset(
                                'assets/images/profile-cover.png',
                                fit: BoxFit.cover,
                                cacheWidth: 1200,
                                errorBuilder: (_, __, ___) =>
                                    _buildBannerFallback(colors),
                              ),
                            if (eqThemeColors.isNotEmpty)
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 4,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: eqThemeColors.length > 1
                                          ? eqThemeColors
                                          : [
                                              eqThemeColors.first,
                                              colors.primary,
                                            ],
                                    ),
                                  ),
                                ),
                              ),
                            if (eqEffect != null)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: const Alignment(0.75, -0.6),
                                        radius: 0.9,
                                        colors: [
                                          (eqThemeColors.isNotEmpty
                                                  ? eqThemeColors.last
                                                  : colors.primary)
                                              .withValues(alpha: 0.28),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            for (final sticker in eqStickers)
                              Positioned(
                                left: (((sticker['x'] as num?)?.toDouble() ??
                                            0.5) *
                                        cardWidth)
                                    .clamp(8.0, cardWidth - 36.0)
                                    .toDouble(),
                                top: (((sticker['y'] as num?)?.toDouble() ??
                                            0.35) *
                                        bannerHeight)
                                    .clamp(8.0, bannerHeight - 40.0)
                                    .toDouble(),
                                child: IgnorePointer(
                                  child: Transform.rotate(
                                    angle: (((sticker['rotation'] as num?)
                                                ?.toDouble() ??
                                            0) *
                                        math.pi /
                                        180),
                                    child: Text(
                                      _emeraldStickerEmoji(sticker),
                                      style: const TextStyle(fontSize: 28),
                                    ),
                                  ),
                                ),
                              ),
                            if (isOwn)
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: GestureDetector(
                                  onTap: () async {
                                    final value =
                                        await showKiruxOptionsSheet<String>(
                                      context,
                                      title: 'Banner del perfil',
                                      options: [
                                        const KiruxSheetOption<String>(
                                          value: 'change',
                                          label: 'Cambiar banner',
                                          icon: Icons.photo_camera_rounded,
                                        ),
                                        if (bannerUrl != null &&
                                            bannerUrl.isNotEmpty)
                                          const KiruxSheetOption<String>(
                                            value: 'remove',
                                            label: 'Quitar banner',
                                            icon: Icons.delete_outline_rounded,
                                            destructive: true,
                                          ),
                                      ],
                                    );
                                    if (!mounted || value == null) return;
                                    if (value == 'change') _pickBanner();
                                    if (value == 'remove') _removeBanner();
                                  },
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.55),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.18),
                                      ),
                                    ),
                                    child: _isUploadingBanner
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const AdaptiveIcon(
                                            Icons.photo_camera_rounded,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: avatarTop,
                      left: 16,
                      width: cutoutContentWidth,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: isOwn ? _pickAvatar : null,
                            onLongPress: isOwn ? _showAvatarRingPicker : null,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: avatarSize,
                                  height: avatarSize,
                                  padding: EdgeInsets.all(
                                      eqFrameColors.length > 1 ? 3.5 : 0),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: eqFrameColors.length > 1
                                        ? LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: eqFrameColors,
                                          )
                                        : null,
                                    border: eqFrameColors.length > 1
                                        ? null
                                        : Border.all(
                                            color: effectiveAvatarRingColor,
                                            width: 3.5,
                                          ),
                                  ),
                                  child: ClipOval(
                                    child: user.avatarUrl.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: user.avatarUrl,
                                            fit: BoxFit.cover,
                                            placeholder: (_, __) => Container(
                                              color: colors.surface,
                                              child: AdaptiveIcon(
                                                Icons.person,
                                                size: 40,
                                                color: subtextColor,
                                              ),
                                            ),
                                            errorWidget: (_, __, ___) =>
                                                Container(
                                              color: colors.surface,
                                              child: AdaptiveIcon(
                                                Icons.person,
                                                size: 40,
                                                color: subtextColor,
                                              ),
                                            ),
                                          )
                                        : Container(
                                            color: colors.surface,
                                            child: AdaptiveIcon(
                                              Icons.person,
                                              size: 40,
                                              color: subtextColor,
                                            ),
                                          ),
                                  ),
                                ),
                                if (isOwn)
                                  Positioned(
                                    right: -2,
                                    bottom: -2,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.bg,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: _isUploadingAvatar
                                          ? SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: colors.onPrimary,
                                              ),
                                            )
                                          : AdaptiveIcon(
                                              Icons.photo_camera_rounded,
                                              color: colors.onPrimary,
                                              size: 13,
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(width: avatarNameGap),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          user.fullName,
                                          style: nameStyle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (user.staffRole ==
                                          StaffRole.owner) ...[
                                        const SizedBox(width: 6),
                                        const FounderCrown(size: 20),
                                      ],
                                      if (user.isVerified) ...[
                                        const SizedBox(width: 6),
                                        const AdaptiveIcon(
                                          Icons.verified_rounded,
                                          size: 20,
                                          color: Color(0xFF1D9BF0),
                                          semanticLabel: 'Cuenta verificada',
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '@${user.username}',
                                    style: usernameStyle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  if (isOwn ||
                      earnedBadges.isNotEmpty ||
                      user.isStaff ||
                      user.isBetaTester ||
                      user.accountPrivate) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (user.staffRole == StaffRole.dev)
                                const _ProfileBadgeChip(
                                  label: 'DESARROLLADOR',
                                  icon: Icons.code_rounded,
                                  color: Color(0xFFB68CFF),
                                )
                              else if (user.staffRole == StaffRole.admin)
                                const _ProfileBadgeChip(
                                  label: 'ADMIN',
                                  icon: Icons.bolt_rounded,
                                  color: Color(0xFF39D98A),
                                )
                              else if (user.staffRole == StaffRole.mod)
                                const _ProfileBadgeChip(
                                  label: 'MODERADOR',
                                  icon: Icons.shield_rounded,
                                  color: Color(0xFF70A7FF),
                                ),
                              if (user.isBetaTester ||
                                  user.staffRole == StaffRole.betatester)
                                const _ProfileBadgeChip(
                                  label: 'BETA TESTER',
                                  icon: Icons.science_rounded,
                                  color: Color(0xFF49D8E8),
                                ),
                              if (user.accountPrivate)
                                const _ProfileBadgeChip(
                                  label: 'CUENTA PRIVADA',
                                  icon: Icons.lock_rounded,
                                  color: Color(0xFFFFC857),
                                ),
                              for (final badge in visibleBadges)
                                GestureDetector(
                                  onTap: () =>
                                      _showProfileBadgeSheet(badge, colors),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: BadgeIcon(
                                      badgeId: badge.id,
                                      badgeName: badge.name,
                                      iconUrl: badge.iconUrl,
                                      iconText: badge.iconEmoji,
                                      iconData: badge.icon,
                                      accentColor: badge.rarityColor,
                                      size: 20,
                                      showTooltip: false,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    BadgesScreen(userId: user.id, isOwn: isOwn),
                              ),
                            );
                            if (mounted && isOwn) await _load(silent: true);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: colors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Insignias'),
                        ),
                      ],
                    ),
                  ],
                  if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildProfileBio(
                      user.bio!.trim(),
                      textColor,
                      colors.primary,
                    ),
                  ],
                  if (user.website != null &&
                      user.website!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        final uri = Uri.tryParse(user.website!.trim());
                        if (uri != null &&
                            const {
                              'http',
                              'https',
                            }.contains(uri.scheme.toLowerCase()) &&
                            uri.host.isNotEmpty &&
                            uri.userInfo.isEmpty) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AdaptiveIcon(
                            Icons.link_rounded,
                            size: 17,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              user.website!.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileStatItem(
                          icon: Icons.chat_bubble_outline_rounded,
                          count: user.postsCount,
                          label: 'Publicaciones',
                          onTap: isLocked ? null : _scrollToProfilePosts,
                        ),
                      ),
                      Container(
                        height: 28,
                        width: 1,
                        color: colors.border.withValues(alpha: 0.5),
                      ),
                      Expanded(
                        child: Center(
                          child: _ProfileStatItem(
                            icon: Icons.group_outlined,
                            count: user.followersCount,
                            label: 'Seguidores',
                            onTap: _openFollowers,
                          ),
                        ),
                      ),
                      Container(
                        height: 28,
                        width: 1,
                        color: colors.border.withValues(alpha: 0.5),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _ProfileStatItem(
                            icon: Icons.person_add_alt_1_outlined,
                            count: user.followingCount,
                            label: 'Siguiendo',
                            onTap: _openFollowing,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isOwn) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: FilledButton.icon(
                            onPressed: _editProfile,
                            icon: const AdaptiveIcon(Icons.edit_rounded, size: 17),
                            label: const Text(
                              'Editar perfil',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              minimumSize: const Size.fromHeight(46),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final handle = user.username;
                              SharePlus.instance.share(
                                ShareParams(
                                  text:
                                      'Mira el perfil de @$handle en Kirux: https://kirux.eu/@$handle',
                                ),
                              );
                            },
                            icon: AdaptiveIcon(Icons.ios_share_rounded,
                                size: 17, color: textColor),
                            label: Text(
                              'Compartir',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: colors.card,
                              side: BorderSide(color: colors.border),
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!isOwn) ...[
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final followButton = FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            backgroundColor: (_isFollowing || _isRequested)
                                ? colors.card
                                : colors.primary,
                            foregroundColor: (_isFollowing || _isRequested)
                                ? colors.text
                                : colors.onPrimary,
                            side: (_isFollowing || _isRequested)
                                ? BorderSide(color: colors.border)
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: _isBlocked || _isTogglingFollow
                              ? null
                              : _toggleFollow,
                          child: _isTogglingFollow
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AdaptiveIcon(
                                      _isFollowing
                                          ? Icons.check_rounded
                                          : (_isRequested
                                              ? Icons.schedule_rounded
                                              : Icons.person_add_alt_1_rounded),
                                      size: 17,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      _isFollowing
                                          ? 'Siguiendo'
                                          : (_isRequested
                                              ? 'Solicitado'
                                              : (isLocked
                                                  ? 'Solicitar seguir'
                                                  : 'Seguir')),
                                    ),
                                  ],
                                ),
                        );
                        final messageButton = OutlinedButton.icon(
                          onPressed: isLocked || _isBlocked || _isStartingChat
                              ? null
                              : _openDirectMessage,
                          icon: _isStartingChat
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const AdaptiveIcon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 18,
                                ),
                          label: const Text('Mensaje'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.card,
                            foregroundColor: textColor,
                            minimumSize: const Size.fromHeight(48),
                            side: BorderSide(color: colors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        );

                        return Row(
                          children: [
                            Expanded(child: followButton),
                            const SizedBox(width: 8),
                            Expanded(child: messageButton),
                          ],
                        );
                      },
                    ),
                  ],
                  if (isLocked || _isBlocked) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        AdaptiveIcon(
                          _isBlocked
                              ? Icons.block_rounded
                              : Icons.lock_outline_rounded,
                          size: 18,
                          color: _isBlocked ? colors.error : subtextColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _isBlocked
                                ? 'Has bloqueado a esta cuenta. Desbloquéala desde el menú para volver a interactuar.'
                                : 'Esta cuenta es privada. Síguela para ver sus publicaciones.',
                            style: TextStyle(
                              color: _isBlocked ? colors.error : subtextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            ],
          );
        },
      ),
    );
  }

  void _showProfileBadgeSheet(BadgeModel badge, AppColors colors) {
    final awardedAt = badge.awardedAt ?? badge.claimedAt;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                top: BorderSide(color: colors.border.withValues(alpha: 0.7)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Container(
                  width: 78,
                  height: 78,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.card,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: badge.rarityColor.withValues(alpha: 0.55),
                      width: 1.8,
                    ),
                  ),
                  child: BadgeIcon(
                    badgeId: badge.id,
                    badgeName: badge.name,
                    iconUrl: badge.iconUrl,
                    iconText: badge.iconEmoji,
                    iconData: badge.icon,
                    accentColor: badge.rarityColor,
                    size: 46,
                    simple: true,
                    showTooltip: false,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  badge.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 5),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: badge.rarityLabel,
                        style: TextStyle(
                          color: badge.rarityColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      TextSpan(
                        text: ' \u00b7 Conseguida',
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (badge.description?.trim().isNotEmpty == true ||
                    awardedAt != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (badge.description?.trim().isNotEmpty == true)
                          Text(
                            badge.description!.trim(),
                            style: TextStyle(
                              color: colors.text.withValues(alpha: 0.9),
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        if (awardedAt != null) ...[
                          if (badge.description?.trim().isNotEmpty == true)
                            const SizedBox(height: 8),
                          Text(
                            'Obtenida el ${MaterialLocalizations.of(sheetContext).formatMediumDate(awardedAt.toLocal())}',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfilePostsSkeleton(AppColors colors) {
    Widget block(double width, double height, {double radius = 9}) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.border.withValues(alpha: 0.36),
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    block(42, 42, radius: 21),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        block(126, 13),
                        const SizedBox(height: 7),
                        block(68, 10),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                block(double.infinity, 13),
                const SizedBox(height: 8),
                block(206, 13),
                const SizedBox(height: 16),
                block(double.infinity, 160, radius: 14),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildProfilePostsError(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 38),
      child: Column(
        children: [
          AdaptiveIcon(Icons.cloud_off_rounded, size: 40, color: colors.subtext),
          const SizedBox(height: 12),
          Text(
            _postsLoadError ?? 'No se pudieron cargar las publicaciones.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.text, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _postsLoading ? null : () => _loadPosts(),
            icon: _postsLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primary,
                    ),
                  )
                : const AdaptiveIcon(Icons.refresh_rounded, size: 18),
            label: Text(_postsLoading ? 'Cargando…' : 'Reintentar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = Provider.of<AuthService>(context);
    final currentId = auth.currentUserId;
    final isOwn = currentId != null && _user?.id == currentId;
    final isAdmin = _isAdmin ||
        (isOwn &&
            (_user?.isMod == true ||
                _user?.isDev == true ||
                _user?.isCeo == true));

    final isPrivateAndLocked =
        (_user?.accountPrivate == true) && !isOwn && !_isFollowing;

    final cardBg = colors.card;
    final textColor = colors.text;
    final subtextColor = colors.subtext;

    final displayedPosts = _getDisplayedPosts();

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        automaticallyImplyLeading: false,
        leading: (widget.isMainTab ||
                widget.onBackToHome != null ||
                Navigator.of(context).canPop() ||
                widget.userId != null ||
                widget.initialUsername != null)
            ? IconButton(
                icon: AdaptiveIcon(
                  Icons.arrow_back_ios_new_rounded,
                  color: colors.text,
                ),
                tooltip: widget.isMainTab ? 'Ir al inicio' : 'Volver atrás',
                onPressed: () {
                  if (widget.isMainTab || widget.onBackToHome != null) {
                    widget.onBackToHome?.call();
                    return;
                  }
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                    return;
                  }
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                    (route) => false,
                  );
                },
              )
            : null,
        title: Text(
          _user?.fullName ?? 'Perfil',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: colors.text,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar en Kirux',
            icon: AdaptiveIcon(Icons.search_rounded, color: colors.text),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          if (isOwn)
            IconButton(
              tooltip: 'Cambiar de cuenta',
              icon: AdaptiveIcon(Icons.swap_horiz_rounded, color: colors.primary),
              onPressed: () => AccountSwitcherSheet.show(context),
            ),
          if (isAdmin)
            IconButton(
              tooltip: 'Panel de Administraci\\u00f3n',
              icon: Transform.translate(
                offset: const Offset(0, 4),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: AdaptiveIcon(
                    Icons.shield_rounded,
                    color: colors.primary,
                    size: 20,
                  ),
                ),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminScreen()),
              ),
            ),
          if (!isOwn && _user != null) ...[
            IconButton(
              tooltip: 'Compartir perfil',
              icon: AdaptiveIcon(Icons.ios_share_rounded, color: colors.text),
              onPressed: () {
                final user = _user!;
                SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Mira el perfil de @${user.username} en Kirux: https://kirux.eu/@${user.username}',
                  ),
                );
              },
            ),
            IconButton(
              tooltip: _isBlocked ? 'Desbloquear usuario' : 'Bloquear usuario',
              icon: AdaptiveIcon(
                _isBlocked ? Icons.lock_open_rounded : Icons.block_rounded,
                color: _isBlocked ? Colors.green : colors.error,
              ),
              onPressed: _toggleBlockUser,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? _buildProfileLoadingSkeleton(colors)
          : _user == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AdaptiveIcon(
                          Icons.person_off_rounded,
                          size: 56,
                          color: subtextColor,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No se pudo cargar el perfil',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Verifica tu conexi\\u00f3n a internet o intenta nuevamente',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: subtextColor),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _load,
                          icon: const AdaptiveIcon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _load(silent: true),
                  color: colors.primary,
                  child: isPrivateAndLocked
                      ? CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: _buildHeaderCard(
                                colors: colors,
                                cardBg: cardBg,
                                textColor: textColor,
                                subtextColor: subtextColor,
                                isOwn: isOwn,
                                isAdmin: isAdmin,
                                isLocked: true,
                              ),
                            ),
                            const SliverToBoxAdapter(
                                child: SizedBox(height: 24)),
                          ],
                        )
                      : CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          controller: _profileScrollController,
                          slivers: [
                            SliverToBoxAdapter(
                              child: _buildHeaderCard(
                                colors: colors,
                                cardBg: cardBg,
                                textColor: textColor,
                                subtextColor: subtextColor,
                                isOwn: isOwn,
                                isAdmin: isAdmin,
                                isLocked: false,
                              ),
                            ),
                            SliverToBoxAdapter(
                              key: _profilePostsSectionKey,
                              child: ProfileSectionsScroller(children: [
                                      _profileFilterChip(
                                        'todos',
                                        'Publicaciones',
                                        Icons.grid_on_rounded,
                                        colors,
                                      ),
                                      const SizedBox(width: 8),
                                      _profileFilterChip(
                                        'clips',
                                        'Clips',
                                        Icons.video_library_outlined,
                                        colors,
                                      ),
                                      const SizedBox(width: 8),
                                      _profileFilterChip(
                                        'respuestas',
                                        'Respuestas',
                                        Icons.reply_rounded,
                                        colors,
                                      ),
                                      const SizedBox(width: 8),
                                      _profileFilterChip(
                                        'virales',
                                        'Destacados',
                                        Icons.trending_up_rounded,
                                        colors,
                                      ),
                                      const SizedBox(width: 8),
                                      _profileFilterChip(
                                        'multimedia',
                                        'Multimedia',
                                        Icons.photo_library_outlined,
                                        colors,
                                      ),
                                      if (isOwn) ...[
                                        const SizedBox(width: 8),
                                        _profileFilterChip(
                                          'bookmarks',
                                          'Guardados',
                                          Icons.bookmark_border_rounded,
                                          colors,
                                          onTap: _openBookmarks,
                                        ),
                                      ],

                              ]),
                            ),
                            if (_profileFilter == 'clips') ...[
                              if (_clipsLoading && _userClips.isEmpty)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 48),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                )
                              else if (_userClips.isEmpty)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        24, 30, 24, 42),
                                    child: Column(
                                      children: [
                                        AdaptiveIcon(
                                          Icons.video_library_outlined,
                                          size: 42,
                                          color: subtextColor,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          isOwn
                                              ? 'Aún no has publicado clips'
                                              : 'Aún no hay clips',
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          isOwn
                                              ? 'Tus clips aparecerán aquí separados de tus publicaciones.'
                                              : 'Cuando publique clips, aparecerán en esta sección.',
                                          style: TextStyle(
                                            color: subtextColor,
                                            fontSize: 13,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 4, 16, 16),
                                  sliver: SliverGrid(
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 3,
                                      crossAxisSpacing: 6,
                                      mainAxisSpacing: 6,
                                      childAspectRatio: 9 / 15,
                                    ),
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) {
                                        final clip = _userClips[index];
                                        return _ProfileClipTile(
                                          key: ValueKey('profile-clip-${clip.id}'),
                                          clip: clip,
                                          colors: colors,
                                          onTap: () async {
                                            await Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => ClipsScreen(
                                                  active: true,
                                                  initialClipId: clip.id,
                                                  userId: _user?.id,
                                                ),
                                              ),
                                            );
                                            if (mounted && _user != null) {
                                              unawaited(
                                                  _loadUserClips(_user!.id));
                                            }
                                          },
                                        );
                                      },
                                      childCount: _userClips.length,
                                    ),
                                  ),
                                ),
                            ] else if (_postsLoading && _posts.isEmpty)
                              SliverToBoxAdapter(
                                child: _buildProfilePostsSkeleton(colors),
                              )
                            else if (_postsLoadError != null && _posts.isEmpty)
                              SliverToBoxAdapter(
                                child: _buildProfilePostsError(colors),
                              )
                            else if (displayedPosts.isEmpty)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    26,
                                    24,
                                    42,
                                  ),
                                  child: Column(
                                    children: [
                                      AdaptiveIcon(
                                        _profileFilter == 'multimedia'
                                            ? Icons.photo_library_outlined
                                            : Icons.forum_outlined,
                                        size: 42,
                                        color: subtextColor,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _profileFilter == 'multimedia'
                                            ? 'Aún no hay contenido multimedia'
                                            : (isOwn
                                                ? 'Tu perfil empieza aquí'
                                                : 'Aún no hay publicaciones'),
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _profileFilter == 'multimedia'
                                            ? 'Las fotos y vídeos aparecerán en esta sección.'
                                            : (isOwn
                                                ? 'Comparte una idea para empezar la conversación.'
                                                : 'Cuando publique, sus posts aparecerán aquí.'),
                                        style: TextStyle(
                                          color: subtextColor,
                                          fontSize: 13,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      if (_postsHasMore)
                                        TextButton(
                                          onPressed: _postsLoading
                                              ? null
                                              : () =>
                                                  _loadPosts(loadMore: true),
                                          child: Text(
                                            _postsLoading
                                                ? 'Cargando…'
                                                : 'Cargar más publicaciones',
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    if (index == displayedPosts.length) {
                                      return Padding(
                                        padding: const EdgeInsets.all(18),
                                        child: Center(
                                          child: _postsLoading
                                              ? const CircularProgressIndicator()
                                              : TextButton(
                                                  onPressed: () => _loadPosts(
                                                      loadMore: true),
                                                  child: Text(
                                                    _postsLoadError == null
                                                        ? 'Cargar más publicaciones'
                                                        : 'Reintentar carga',
                                                  ),
                                                ),
                                        ),
                                      );
                                    }
                                    final post = displayedPosts[index];
                                    return PostCard(
                                      key: ValueKey(post.id),
                                      post: post,
                                      currentUser: _user,
                                      onLikeToggled: () =>
                                          _toggleProfilePostLike(post),
                                      onDeleted: _load,
                                    );
                                  },
                                  childCount: displayedPosts.length +
                                      (_postsHasMore ? 1 : 0),
                                ),
                              ),
                            const SliverToBoxAdapter(
                                child: SizedBox(height: 24)),
                          ],
                        ),
                ),
    );
  }
}

class _ProfileBadgeInfoCard extends StatelessWidget {
  const _ProfileBadgeInfoCard({
    super.key,
    required this.badge,
    required this.colors,
  });

  final BadgeModel badge;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final awardedAt = badge.awardedAt ?? badge.claimedAt;
    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: BadgeIcon(
                  badgeId: badge.id,
                  badgeName: badge.name,
                  iconUrl: badge.iconUrl,
                  iconText: badge.iconEmoji,
                  iconData: badge.icon,
                  accentColor: badge.rarityColor,
                  size: 23,
                  simple: true,
                  showTooltip: false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(badge.name,
                        style: TextStyle(
                            color: colors.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: badge.rarityLabel,
                            style: TextStyle(
                              color: badge.rarityColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .5,
                            ),
                          ),
                          TextSpan(
                            text: ' \u00b7 Conseguida',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (badge.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(badge.description!,
                style: TextStyle(
                    color: colors.subtext, fontSize: 12, height: 1.4)),
          ],
          if (awardedAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'Obtenida el ${MaterialLocalizations.of(context).formatMediumDate(awardedAt.toLocal())}',
              style: TextStyle(
                  color: colors.subtext.withValues(alpha: .85), fontSize: 11),
            ),
          ],
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: content,
    );
  }
}

class _ProfileBadgeChip extends StatelessWidget {
  const _ProfileBadgeChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Tooltip(
      message: label,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: AdaptiveIcon(
          icon,
          size: 19,
          color: colors.isDark ? color : colors.primaryDark,
        ),
      ),
    );
  }
}

class _ProfileStatItem extends StatelessWidget {
  const _ProfileStatItem({
    required this.icon,
    required this.count,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final int count;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AdaptiveIcon(icon, size: 17, color: colors.primary),
        const SizedBox(height: 4),
        Text(
          '$count',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: colors.subtext,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );

    if (onTap != null) {
      return Semantics(
        button: true,
        label: '$count $label',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68, minWidth: 52),
              child: Center(child: content),
            ),
          ),
        ),
      );
    }
    return content;
  }
}

class _FollowListScreen extends StatefulWidget {
  const _FollowListScreen({
    required this.userId,
    required this.type,
    required this.title,
  });

  final String userId;
  final String type;
  final String title;

  @override
  State<_FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<_FollowListScreen> {
  late Future<List<UserModel>> _usersFuture;

  Future<List<UserModel>> _fetchUsers() => widget.type == 'followers'
      ? ApiService.getFollowers(widget.userId)
      : ApiService.getFollowing(widget.userId);

  @override
  void initState() {
    super.initState();
    _usersFuture = _fetchUsers();
  }

  Future<void> _refresh() async {
    final next = _fetchUsers();
    setState(() => _usersFuture = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        actions: [
          IconButton(
            tooltip: 'Actualizar lista',
            onPressed: _refresh,
            icon: AdaptiveIcon(Icons.refresh_rounded, color: colors.primary),
          ),
        ],
      ),
      body: FutureBuilder<List<UserModel>>(
        future: _usersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(color: colors.primary),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AdaptiveIcon(
                      Icons.cloud_off_rounded,
                      size: 40,
                      color: colors.subtext,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No se pudo cargar la lista.',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _refresh,
                      icon: const AdaptiveIcon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            );
          }
          final profiles = snapshot.data ?? const <UserModel>[];
          if (profiles.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              color: colors.primary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 150),
                  Center(
                    child: AdaptiveIcon(
                      Icons.people_outline_rounded,
                      size: 42,
                      color: colors.subtext,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Todavía no hay usuarios en esta lista.',
                      style: TextStyle(color: colors.subtext),
                    ),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            color: colors.primary,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: profiles.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: colors.border.withValues(alpha: 0.6),
              ),
              itemBuilder: (context, index) {
                final user = profiles[index];
                return ListTile(
                  minVerticalPadding: 10,
                  leading: CircleAvatar(
                    backgroundColor: colors.cardElevated,
                    backgroundImage: user.avatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(user.avatarUrl)
                        : null,
                    child: user.avatarUrl.isEmpty
                        ? AdaptiveIcon(Icons.person, color: colors.subtext)
                        : null,
                  ),
                  title: Text(
                    user.fullName,
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '@${user.username}',
                    style: TextStyle(color: colors.subtext),
                  ),
                  trailing: AdaptiveIcon(
                    Icons.chevron_right_rounded,
                    color: colors.subtext,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(userId: user.id),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ProfileBannerNotchClipper extends CustomClipper<Path> {
  final double notchWidth;
  final double notchHeight;
  final double cornerRadius;

  const _ProfileBannerNotchClipper({
    required this.notchWidth,
    required this.notchHeight,
    this.cornerRadius = 12.0,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final nw = notchWidth.clamp(0.0, w);
    final nh = notchHeight.clamp(0.0, h);

    if (nw <= 0 || nh <= 0) {
      return Path()..addRect(Rect.fromLTWH(0, 0, w, h));
    }

    final maxR = math.min(
      math.min(nw / 2, (w - nw) / 2),
      nh / 2,
    );
    final r = cornerRadius.clamp(0.0, math.max(0.0, maxR));

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(nw + r, h)
      ..quadraticBezierTo(nw, h, nw, h - r)
      ..lineTo(nw, h - nh + r)
      ..quadraticBezierTo(nw, h - nh, nw - r, h - nh)
      ..lineTo(0, h - nh)
      ..close();

    return path;
  }

  @override
  bool shouldReclip(covariant _ProfileBannerNotchClipper oldClipper) {
    return oldClipper.notchWidth != notchWidth ||
        oldClipper.notchHeight != notchHeight ||
        oldClipper.cornerRadius != cornerRadius;
  }
}

class _ProfileClipTile extends StatefulWidget {
  final ClipModel clip;
  final AppColors colors;
  final VoidCallback onTap;

  const _ProfileClipTile({
    super.key,
    required this.clip,
    required this.colors,
    required this.onTap,
  });

  @override
  State<_ProfileClipTile> createState() => _ProfileClipTileState();
}

class _ProfileClipTileState extends State<_ProfileClipTile> {
  VideoPlayerController? _thumbController;
  bool _thumbReady = false;

  @override
  void initState() {
    super.initState();
    if (widget.clip.coverUrl.trim().isEmpty) {
      _initThumb();
    }
  }

  Future<void> _initThumb() async {
    final url = widget.clip.videoUrl.trim();
    if (url.isEmpty) return;
    final ctrl = VideoPlayerController.networkUrl(
      Uri.parse(url),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _thumbController = ctrl;
    try {
      await ctrl.initialize().timeout(const Duration(seconds: 12));
      await ctrl.setVolume(0);
      if (widget.clip.edit.startMs > 0) {
        await ctrl.seekTo(Duration(milliseconds: widget.clip.edit.startMs));
      }
      if (mounted) setState(() => _thumbReady = true);
    } catch (_) {
      // Fallback gradient tile stays visible
    }
  }

  @override
  void dispose() {
    _thumbController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    final ctrl = _thumbController;
    final size = ctrl?.value.size;
    final safeW = (size != null && size.width > 0) ? size.width : 1080.0;
    final safeH = (size != null && size.height > 0) ? size.height : 1920.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: const Color(0xFF101512),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (clip.coverUrl.trim().isNotEmpty)
                CachedNetworkImage(
                  imageUrl: clip.coverUrl.trim(),
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const Center(
                    child: AdaptiveIcon(
                      Icons.play_arrow_rounded,
                      color: Colors.white38,
                      size: 32,
                    ),
                  ),
                )
              else if (_thumbReady && ctrl != null)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: safeW,
                    height: safeH,
                    child: VideoPlayer(ctrl),
                  ),
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        widget.colors.cardElevated,
                        const Color(0xFF0A0E0C),
                      ],
                    ),
                  ),
                  child: const Center(
                    child: AdaptiveIcon(
                      Icons.play_arrow_rounded,
                      color: Colors.white38,
                      size: 32,
                    ),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.55, 1.0],
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
              ),
              Positioned(
                left: 6,
                right: 6,
                bottom: 6,
                child: Row(
                  children: [
                    const AdaptiveIcon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${clip.likes}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
