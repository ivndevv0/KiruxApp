import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/api/emeralds_api.dart';
import '../../models/user/user_model.dart';
import '../../models/post/post_model.dart';
import '../../models/badges/badge_model.dart';
import '../../widgets/common/badge_icon.dart';
import '../../widgets/common/sponsor_role_mark.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart' show PostCard, HomeScreen;
import '../settings/settings_screen.dart';
import '../admin/admin_screen.dart';
import 'bookmarks_screen.dart';
import 'edit_profile_screen.dart';
import 'badges_screen.dart';
import '../suggestions/suggestions_screen.dart';
import '../../widgets/sheets/account_switcher_sheet.dart';
import '../../widgets/effects/seasonal_particles_overlay.dart';
import '../../services/system/app_refresh_service.dart';
import '../../utils/url_helper.dart';
import '../../widgets/dialogs/profile_media_cropper_dialog.dart';
import '../chat/chat_screen.dart';
import '../shop/emerald_shop_screen.dart';
import 'package:flutter/gestures.dart';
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
  Map<String, dynamic> _profileCosmetics = const {};
  int _profileCosmeticsGeneration = 0;
  int _badgeLoadGeneration = 0;
  List<PostModel> _posts = [];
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
    _profileScrollController.addListener(_onProfileScroll);
    _load();
    AppRefreshService.instance.registerListener(_refreshKey, () async {
      if (mounted) await _load(silent: true);
    });
  }

  @override
  void dispose() {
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
      // Ignore any responses started for the previous profile. A reused
      // ProfileScreen can otherwise display the old profile/posts briefly.
      _profileLoadGeneration++;
      _postsLoadGeneration++;
      AppRefreshService.instance.unregisterListener(
          'profile_${oldWidget.userId ?? oldWidget.initialUsername ?? "current"}');
      _user = null;
      _userBadges = const [];
      _profileCosmetics = const {};
      _profileCosmeticsGeneration++;
      _badgeLoadGeneration++;
      _posts = [];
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
        fetchedUser =
            await ApiService.getProfile(widget.userId!, viewerId: currentId);
      } else if (widget.initialUsername != null) {
        fetchedUser =
            await ApiService.getProfileByUsername(widget.initialUsername!);
      } else if (currentId != null) {
        fetchedUser =
            await ApiService.getProfile(currentId, viewerId: currentId);
      } else {
        fetchedUser = null;
      }
      if (!mounted || generation != _profileLoadGeneration) return;
      final ringPrefs = await SharedPreferences.getInstance();
      if (!mounted || generation != _profileLoadGeneration) return;
      setState(() {
        _user = fetchedUser;
        _avatarRingColor = _parseRingColor(fetchedUser?.avatarRingColor) ??
            _parseRingColor(ringPrefs
                .getString('avatar_ring_color_${fetchedUser?.id ?? ''}')) ??
            const Color(0xFF00C853);
        _isFollowing = fetchedUser?.isFollowing ?? false;
        _isBlocked = fetchedUser?.isBlockedByMe ?? false;
        _isAdmin = fetchedUser?.isAdmin ?? false;
        _isLoading = false;
      });
      if (fetchedUser != null) {
        _loadUserBadges(fetchedUser.id, isOwn: fetchedUser.id == currentId);
        _loadProfileCosmetics(fetchedUser.id);
      } else {
        _userBadges = const [];
        _profileCosmetics = const {};
      }
      // Refresh posts alongside profile fields even during silent refreshes.
      // Skipping this left the profile stale after returning from post flows.
      if (fetchedUser != null && mounted) await _loadPosts();
    } catch (e) {
      debugPrint('Profile error: $e');
      if (mounted && generation == _profileLoadGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadProfileCosmetics(String userId) async {
    final generation = ++_profileCosmeticsGeneration;
    try {
      final response = await EmeraldsApi.getProfile(userId);
      if (!mounted ||
          generation != _profileCosmeticsGeneration ||
          _user?.id != userId) {
        return;
      }
      setState(() => _profileCosmetics = response);
    } catch (_) {
      if (mounted && generation == _profileCosmeticsGeneration) {
        setState(() => _profileCosmetics = const {});
      }
    }
  }

  Map<String, dynamic> _cosmeticMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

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
          () => _userBadges = badges.where((badge) => badge.owned).toList());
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
              Text('Color del aro',
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: palette.text)),
              const SizedBox(height: 4),
              Text('Personaliza el borde de tu foto de perfil.',
                  style: TextStyle(color: palette.subtext)),
              const SizedBox(height: 14),
              ...options.map((option) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: option.value ?? const Color(0xFF00C853),
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.border),
                        )),
                    title: Text(option.key,
                        style: TextStyle(
                            color: palette.text, fontWeight: FontWeight.w600)),
                    trailing:
                        ((option.value ?? const Color(0xFF00C853)).toARGB32() ==
                                _avatarRingColor.toARGB32())
                            ? Icon(Icons.check_rounded, color: palette.primary)
                            : null,
                    onTap: () => Navigator.pop(
                        ctx, option.value ?? const Color(0xFF00C853)),
                  )),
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
      // Keep the preference locally if the account API has not yet rolled out
      // the optional avatar_ring_color column.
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
          setState(() =>
              _postsLoadError = 'No se pudieron cargar las publicaciones.');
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
    final displayed = List<PostModel>.of(_posts);
    if (_profileFilter == 'multimedia') {
      displayed.removeWhere((post) =>
          post.imageUrls.isEmpty &&
          (post.imageUrl == null || post.imageUrl!.isEmpty) &&
          (post.videoUrl == null || post.videoUrl!.isEmpty) &&
          (post.stickerUrl == null || post.stickerUrl!.isEmpty));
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

  Future<void> _openEmeraldShop() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EmeraldShopScreen()),
    );
    if (mounted && _user != null) await _loadProfileCosmetics(_user!.id);
  }

  Future<void> _openBadges({required bool canEdit}) async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BadgesScreen(userId: user.id, isOwn: canEdit),
      ),
    );
    if (mounted && canEdit) await _load(silent: true);
  }

  Widget _buildProfileBio(String bio, Color color, Color linkColor,
      {String? fontFamily}) {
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
      spans.add(TextSpan(
        text: url,
        style:
            TextStyle(color: linkColor, decoration: TextDecoration.underline),
        recognizer: TapGestureRecognizer()
          ..onTap = () =>
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      ));
      if (trailing.isNotEmpty) spans.add(TextSpan(text: trailing));
      cursor = match.end;
    }
    if (cursor < bio.length) spans.add(TextSpan(text: bio.substring(cursor)));
    return RichText(
        text: TextSpan(
            style: TextStyle(
                fontFamily: fontFamily,
                color: color,
                height: 1.35,
                fontSize: 13.5),
            children: spans));
  }

  Widget _profileFilterChip(
      String value, String label, IconData icon, AppColors colors,
      {VoidCallback? onTap}) {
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
              color: selected ? colors.primary : colors.cardElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: selected
                      ? colors.primary
                      : colors.border.withValues(alpha: 0.75)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 16, color: selected ? colors.onPrimary : colors.text),
                const SizedBox(width: 7),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? colors.onPrimary : colors.text,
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
    setState(() => _isTogglingFollow = true);
    try {
      await ApiService.toggleFollow(_user!.id);
      setState(() => _isFollowing = !_isFollowing);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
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
        title: Text(isBlocking
            ? 'Bloquear a @${_user!.username}?'
            : 'Desbloquear a @${_user!.username}?'),
        content: Text(isBlocking
            ? 'No podr\\u00e0 enviarte mensajes directos ni ver tus publicaciones. Si se siguen, dejar\\u00e9n de seguirse mutuamente.'
            : 'Podr\\u00e0 volver a interactuar contigo y enviarte mensajes directos.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor:
                    isBlocking ? Colors.redAccent : Colors.greenAccent),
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
            content:
                Text(isBlocking ? 'Usuario bloqueado' : 'Usuario desbloqueado'),
            backgroundColor: isBlocking ? Colors.redAccent : Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _pickBanner({ImageSource source = ImageSource.gallery}) async {
    if (_user == null) return;
    final auth = Provider.of<AuthService>(context, listen: false);
    final currentId = auth.currentUserId;
    final isOwn = currentId != null && _user?.id == currentId;
    if (!isOwn) return;
    final picked = await ImagePicker()
        .pickImage(source: source, imageQuality: 90, maxWidth: 1400);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final cropped = await ProfileMediaCropperDialog.show(
      context,
      imageBytes: bytes,
      isAvatar: false,
    );
    if (cropped == null) return;
    setState(() => _isUploadingBanner = true);
    try {
      final url = await ApiService.uploadBanner(cropped, throwOnError: true);
      if (url != null) {
        await ApiService.updateProfile(
          fullName: _user!.fullName,
          username: _user!.username,
          bio: _user!.bio ?? '',
          avatarUrl: _user!.avatarUrl,
          bannerUrl: url,
          accountPrivate: _user!.accountPrivate,
          showOnline: _user!.showOnline,
          showBirthDate: _user!.showBirthDate,
          allowTagging: _user!.allowTagging,
          dmPrivacy: _user!.dmPrivacy,
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(children: [
                Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Banner actualizado con \\u00c9xito'),
              ]),
              backgroundColor: AppTheme.primaryColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al actualizar banner: $e'),
            backgroundColor: Colors.red));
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
        fullName: _user!.fullName,
        username: _user!.username,
        bio: _user!.bio ?? '',
        avatarUrl: _user!.avatarUrl,
        bannerUrl: '',
        accountPrivate: _user!.accountPrivate,
        showOnline: _user!.showOnline,
        showBirthDate: _user!.showBirthDate,
        allowTagging: _user!.allowTagging,
        dmPrivacy: _user!.dmPrivacy,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Banner actualizado con \\u00c9xito'),
            ]),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al actualizar banner: $e'),
            backgroundColor: Colors.red));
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
                err.isNotEmpty ? err : 'No se pudo iniciar la conversación'),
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
    final picked = await ImagePicker()
        .pickImage(source: source, imageQuality: 90, maxWidth: 800);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final cropped = await ProfileMediaCropperDialog.show(
      context,
      imageBytes: bytes,
      isAvatar: true,
    );
    if (cropped == null) return;
    setState(() => _isUploadingAvatar = true);
    try {
      final url = await ApiService.uploadAvatar(cropped, throwOnError: true);
      if (url != null) {
        await ApiService.updateProfile(
          fullName: _user!.fullName,
          username: _user!.username,
          bio: _user!.bio ?? '',
          avatarUrl: url,
          bannerUrl: _user!.bannerUrl ?? '',
          accountPrivate: _user!.accountPrivate,
          showOnline: _user!.showOnline,
          showBirthDate: _user!.showBirthDate,
          allowTagging: _user!.allowTagging,
          dmPrivacy: _user!.dmPrivacy,
        );
        await auth.refreshProfile();
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(children: [
                Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Foto de perfil actualizada con éxito'),
              ]),
              backgroundColor: AppTheme.primaryColor,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al actualizar avatar: $e'),
            backgroundColor: Colors.red));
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
    final equipped = _cosmeticMap(_profileCosmetics['equipped']);
    final profileFrame = _cosmeticMap(equipped['frame']);
    final profileTheme = _cosmeticMap(equipped['theme']);
    final profileEffect = _cosmeticMap(equipped['effect']);
    final profileFont = _cosmeticMap(equipped['font']);
    final themeMetadata = _cosmeticMap(profileTheme['metadata']);
    final rawThemeColors = themeMetadata['colors'] is List
        ? List<dynamic>.from(themeMetadata['colors'] as List)
        : const <dynamic>[];
    Color themeColor(dynamic value, Color fallback) =>
        _parseRingColor(value?.toString()) ?? fallback;
    final windows98 = themeMetadata['style'] == 'windows98';
    final skyGlass = themeMetadata['style'] == 'sky_glass' ||
        profileTheme['id'] == 'sky_glass' ||
        profileTheme['id'] == 'theme_sky_glass';
    final headerCardBg = skyGlass
        ? const Color(0xFFB7E6F7).withValues(alpha: 0.22)
        : rawThemeColors.isNotEmpty
            ? themeColor(rawThemeColors.first, cardBg)
            : cardBg;
    final headerTextColor = windows98 ? const Color(0xFF101820) : textColor;
    final frameMetadata = _cosmeticMap(profileFrame['metadata']);
    final rawFrameColors = frameMetadata['colors'] is List
        ? List<dynamic>.from(frameMetadata['colors'] as List)
        : const <dynamic>[];
    final equippedFrameColor = rawFrameColors.isNotEmpty
        ? themeColor(rawFrameColors.first, _avatarRingColor)
        : _avatarRingColor;
    final frameGradientColors = rawFrameColors.length > 1
        ? rawFrameColors
            .take(3)
            .map((value) => themeColor(value, equippedFrameColor))
            .toList()
        : [
            equippedFrameColor,
            equippedFrameColor.withValues(alpha: 0.62),
          ];
    final frameGradient = LinearGradient(
      colors: frameGradientColors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final effectStyle =
        _cosmeticMap(profileEffect['metadata'])['style']?.toString() ?? '';
    final profileFontFamily =
        _cosmeticMap(profileFont['metadata'])['fontFamily']?.toString();
    final profileStickers = equipped['stickers'] is List
        ? List<Map<String, dynamic>>.from((equipped['stickers'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item)))
        : const <Map<String, dynamic>>[];
    final screenWidth = MediaQuery.sizeOf(context).width;
    // The Card has 16 px outer margins on both sides. Use its content width so
    // saved sticker coordinates line up with the shop preview and stay visible.
    final bannerContentWidth =
        (screenWidth - 32).clamp(1.0, screenWidth).toDouble();
    final bannerHeight = (screenWidth * 0.34).clamp(118.0, 170.0).toDouble();
    final avatarSize = screenWidth < 370 ? 70.0 : 78.0;
    final titleFontSize = (screenWidth * 0.058).clamp(20.0, 24.0).toDouble();
    final earnedBadges = _userBadges.where((badge) => badge.owned).toList();
    var visibleBadgeIds = user.featuredBadgeIds
        .where((id) => earnedBadges.any((badge) => badge.id == id))
        .take(3)
        .toList();
    if (visibleBadgeIds.isEmpty &&
        user.equippedBadgeId != null &&
        earnedBadges.any((badge) => badge.id == user.equippedBadgeId)) {
      visibleBadgeIds = [user.equippedBadgeId!];
    }
    final visibleBadges = visibleBadgeIds
        .map((id) => earnedBadges.firstWhere((badge) => badge.id == id))
        .toList();

    return Card(
      color: headerCardBg,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.border.withValues(alpha: 0.55)),
      ),
      elevation: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner superior
          SizedBox(
            height: bannerHeight,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (bannerUrl != null && bannerUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: UrlHelper.thumbnailUrl(
                      bannerUrl,
                      width: (MediaQuery.of(context).size.width *
                              MediaQuery.of(context).devicePixelRatio)
                          .round()
                          .clamp(640, 1600)
                          .toInt(),
                    ),
                    memCacheWidth: (MediaQuery.of(context).size.width *
                            MediaQuery.of(context).devicePixelRatio)
                        .round()
                        .clamp(640, 1600)
                        .toInt(),
                    fit: BoxFit.cover,
                    placeholder: (_, __) => _buildBannerFallback(colors),
                    errorWidget: (_, __, ___) => _buildBannerFallback(colors),
                  )
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: rawThemeColors.length > 1
                            ? [
                                themeColor(
                                    rawThemeColors.first, colors.primary),
                                themeColor(rawThemeColors[1],
                                    colors.primary.withValues(alpha: 0.45)),
                              ]
                            : [
                                colors.primary,
                                colors.primary.withValues(alpha: 0.45),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                if (skyGlass)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _profileScrollController,
                        builder: (context, _) {
                          final offset = _profileScrollController.hasClients
                              ? _profileScrollController.offset
                              : 0.0;
                          final drift = (offset * 0.12) % 64;
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xFFBDEBFF)
                                          .withValues(alpha: 0.18),
                                      const Color(0xFF7ACBEA)
                                          .withValues(alpha: 0.08),
                                      Colors.white.withValues(alpha: 0.12),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 28 - drift,
                                top: 20,
                                child: Icon(Icons.cloud_rounded,
                                    size: 42,
                                    color:
                                        Colors.white.withValues(alpha: 0.56)),
                              ),
                              Positioned(
                                right: 44 + drift * 0.6,
                                top: 48,
                                child: Icon(Icons.cloud_rounded,
                                    size: 30,
                                    color:
                                        Colors.white.withValues(alpha: 0.42)),
                              ),
                              Positioned(
                                right: 115 - drift * 0.35,
                                bottom: 20,
                                child: Icon(Icons.cloud_outlined,
                                    size: 36,
                                    color:
                                        Colors.white.withValues(alpha: 0.34)),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                if (effectStyle == 'aurora')
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF54E7C1).withValues(alpha: 0.24),
                              const Color(0xFF7B8CFF).withValues(alpha: 0.16),
                              Colors.transparent,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (effectStyle == 'cloud_glow') ...[
                  Positioned(
                    left: 24,
                    top: 22,
                    child: Icon(Icons.cloud_rounded,
                        size: 38, color: Colors.white.withValues(alpha: 0.52)),
                  ),
                  Positioned(
                    right: 38,
                    bottom: 19,
                    child: Icon(Icons.cloud_outlined,
                        size: 32,
                        color: const Color(0xFFB7E6F7).withValues(alpha: 0.70)),
                  ),
                ],
                for (final placement in profileStickers)
                  if (placement['item'] is Map)
                    Positioned(
                      left: ((placement['x'] as num?)?.toDouble() ?? .5) *
                              bannerContentWidth -
                          16,
                      top: ((placement['y'] as num?)?.toDouble() ?? .5) *
                              bannerHeight -
                          16,
                      child: Transform.rotate(
                        angle: (((placement['rotation'] as num?)?.toDouble() ??
                                0) *
                            3.1415926535 /
                            180),
                        child: Text(
                          _cosmeticMap(_cosmeticMap(
                                      placement['item'])['metadata'])['emoji']
                                  ?.toString() ??
                              _cosmeticMap(placement['item'])['icon']
                                  ?.toString() ??
                              '✨',
                          style: const TextStyle(fontSize: 27, shadows: [
                            Shadow(color: Colors.black54, blurRadius: 8)
                          ]),
                        ),
                      ),
                    ),
                if (profileEffect.isNotEmpty)
                  Positioned(
                    left: 16,
                    top: 14,
                    child: Icon(
                        effectStyle == 'cloud_glow'
                            ? Icons.cloud_queue_rounded
                            : effectStyle == 'aurora'
                                ? Icons.wb_twilight_rounded
                                : Icons.auto_awesome_rounded,
                        color: Colors.white.withValues(alpha: 0.88),
                        size: 22),
                  ),
                if (isOwn)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: PopupMenuButton<String>(
                      tooltip: 'Editar banner',
                      onSelected: (value) {
                        if (value == 'change') _pickBanner();
                        if (value == 'remove') _removeBanner();
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'change', child: Text('Cambiar banner')),
                        if (bannerUrl != null && bannerUrl.isNotEmpty)
                          const PopupMenuItem(
                              value: 'remove', child: Text('Quitar banner')),
                      ],
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: _isUploadingBanner
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.photo_camera_rounded,
                                color: Colors.white, size: 18),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Sección de Avatar + Info solapada sobre el banner
          Transform.translate(
            offset: const Offset(0, -14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Fila 1: Avatar a la izquierda, Nombre + Username a la derecha
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: isOwn ? _pickAvatar : null,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: avatarSize,
                              height: avatarSize,
                              padding: const EdgeInsets.all(3.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: frameGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: equippedFrameColor.withValues(
                                        alpha: 0.4),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: user.avatarUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: user.avatarUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (_, __) => Container(
                                          color: colors.surface,
                                          child: Icon(Icons.person,
                                              size: 40, color: subtextColor),
                                        ),
                                        errorWidget: (_, __, ___) => Container(
                                          color: colors.surface,
                                          child: Icon(Icons.person,
                                              size: 40, color: subtextColor),
                                        ),
                                      )
                                    : Container(
                                        color: colors.surface,
                                        child: Icon(Icons.person,
                                            size: 40, color: subtextColor),
                                      ),
                              ),
                            ),
                            if (isOwn)
                              Positioned(
                                right: -4,
                                top: -4,
                                child: Material(
                                  color: cardBg,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _showAvatarRingPicker,
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: Icon(Icons.palette_outlined,
                                          size: 15, color: equippedFrameColor),
                                    ),
                                  ),
                                ),
                              ),
                            if (isOwn)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  padding: const EdgeInsets.all(5.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00C853),
                                    shape: BoxShape.circle,
                                    border:
                                        Border.all(color: cardBg, width: 2.5),
                                  ),
                                  child: _isUploadingAvatar
                                      ? const SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white),
                                        )
                                      : const Icon(Icons.photo_camera_rounded,
                                          color: Colors.white, size: 13),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.fullName,
                                      style: TextStyle(
                                        fontSize: titleFontSize,
                                        fontWeight: FontWeight.w900,
                                        color: headerTextColor,
                                        fontFamily: profileFontFamily,
                                        letterSpacing: -0.3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (user.isCeo) ...[
                                    const SizedBox(width: 6),
                                    const Icon(Icons.workspace_premium_rounded,
                                        size: 20, color: Color(0xFFF4B740)),
                                  ] else if (user.isVerified) ...[
                                    const SizedBox(width: 6),
                                    Icon(Icons.verified_rounded,
                                        size: 20, color: colors.primary),
                                  ],
                                  if (user.isSponsor) ...[
                                    const SizedBox(width: 5),
                                    const SponsorRoleMark(size: 12),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '@${user.username}',
                                style: TextStyle(
                                  color: subtextColor.withValues(alpha: 0.8),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Insignias vectoriales y consistentes entre dispositivos.
                  Wrap(
                    spacing: 8,
                    runSpacing: 7,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (user.isDev)
                        const _ProfileBadgeChip(
                          label: 'DESARROLLADOR',
                          icon: Icons.code_rounded,
                          color: Color(0xFFB68CFF),
                        )
                      else if (user.isCeo)
                        const _ProfileBadgeChip(
                          label: 'PROPIETARIO',
                          icon: Icons.workspace_premium_rounded,
                          color: Color(0xFFFFC857),
                        )
                      else if (user.isAdmin)
                        const _ProfileBadgeChip(
                          label: 'ADMIN',
                          icon: Icons.bolt_rounded,
                          color: Color(0xFF39D98A),
                        )
                      else if (user.isMod)
                        const _ProfileBadgeChip(
                          label: 'MODERADOR',
                          icon: Icons.shield_rounded,
                          color: Color(0xFF70A7FF),
                        ),
                      if (user.isBetaTester)
                        const _ProfileBadgeChip(
                          label: 'BETA TESTER',
                          icon: Icons.science_rounded,
                          color: Color(0xFF49D8E8),
                        ),
                      if (user.isSponsor)
                        const _ProfileBadgeChip(
                          label: 'PATROCINADOR',
                          icon: Icons.explore_rounded,
                          color: Color(0xFF3196F5),
                        ),
                      if (user.accountPrivate)
                        const _ProfileBadgeChip(
                          label: 'CUENTA PRIVADA',
                          icon: Icons.lock_rounded,
                          color: Color(0xFFFFC857),
                        ),
                    ],
                  ),
                  if (isOwn || earnedBadges.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final badge in visibleBadges)
                                Tooltip(
                                  message: badge.name,
                                  child: BadgeIcon(
                                    badgeId: badge.id,
                                    badgeName: badge.name,
                                    iconUrl: badge.iconUrl,
                                    iconText: badge.iconEmoji,
                                    iconData: badge.icon,
                                    accentColor: badge.rarityColor,
                                    size: 16,
                                  ),
                                ),
                              if (earnedBadges.length > visibleBadges.length)
                                ActionChip(
                                  label: Text(
                                      '+${earnedBadges.length - visibleBadges.length}'),
                                  tooltip: 'Ver todas las insignias',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _openBadges(canEdit: false),
                                ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openBadges(canEdit: false),
                          icon: const Icon(Icons.workspace_premium_rounded,
                              size: 17),
                          label: const Text('Ver insignias'),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildProfileBio(
                        user.bio!.trim(), headerTextColor, colors.primary,
                        fontFamily: profileFontFamily),
                  ],
                  if (user.website != null &&
                      user.website!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        final uri = Uri.tryParse(user.website!.trim());
                        if (uri != null &&
                            const {'http', 'https'}
                                .contains(uri.scheme.toLowerCase()) &&
                            uri.host.isNotEmpty &&
                            uri.userInfo.isEmpty) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.link_rounded,
                              size: 17, color: colors.primary),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(user.website!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  // Fila 3: Estadísticas con divisores (Publicaciones, Seguidores, Siguiendo)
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
                          child: FilledButton.icon(
                            onPressed: _editProfile,
                            icon: const Icon(Icons.edit_rounded, size: 18),
                            label: const Text('Editar perfil'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              minimumSize: const Size.fromHeight(48),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Tooltip(
                          message: 'Tienda de Esmeraldas',
                          child: Material(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(15),
                            child: InkWell(
                              onTap: _openEmeraldShop,
                              borderRadius: BorderRadius.circular(15),
                              child: Container(
                                width: 50,
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                      color: colors.primary, width: 1.5),
                                ),
                                child: Icon(Icons.diamond_rounded,
                                    color: colors.primary, size: 22),
                              ),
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
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: isLocked || _isBlocked || _isTogglingFollow
                              ? null
                              : _toggleFollow,
                          child: _isTogglingFollow
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isFollowing
                                          ? Icons.check_rounded
                                          : Icons.person_add_alt_1_rounded,
                                      size: 17,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(_isFollowing ? 'Siguiendo' : 'Seguir'),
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
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.chat_bubble_outline_rounded,
                                  size: 18),
                          label: const Text('Mensaje'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            side: BorderSide(
                                color: colors.primary.withValues(alpha: 0.5)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          ),
                        );

                        return Row(
                          children: [
                            Expanded(
                              child: followButton,
                            ),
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
                        Icon(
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
                                color:
                                    _isBlocked ? colors.error : subtextColor),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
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
          Icon(Icons.cloud_off_rounded, size: 40, color: colors.subtext),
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
                        strokeWidth: 2, color: colors.primary),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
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
    final activeUser =
        isOwn || auth.user == null ? _user : UserModel.fromJson(auth.user!);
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
        automaticallyImplyLeading: false,
        leading: (widget.isMainTab ||
                widget.onBackToHome != null ||
                Navigator.of(context).canPop() ||
                widget.userId != null ||
                widget.initialUsername != null)
            ? IconButton(
                icon:
                    Icon(Icons.arrow_back_ios_new_rounded, color: colors.text),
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
              fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        actions: [
          if (isOwn)
            IconButton(
              tooltip: 'Cambiar de cuenta',
              icon: Icon(Icons.swap_horiz_rounded, color: colors.primary),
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
                  child: Icon(Icons.shield_rounded,
                      color: colors.primary, size: 20),
                ),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminScreen()),
              ),
            ),
          if (isOwn)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: colors.text),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              color: colors.cardElevated,
              onSelected: (value) async {
                if (value == 'switch_account') {
                  AccountSwitcherSheet.show(context);
                } else if (value == 'settings') {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                  _load();
                } else if (value == 'edit') {
                  if (_user == null) return;
                  final res = await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => EditProfileScreen(user: _user!)),
                  );
                  if (res == true) _load();
                } else if (value == 'bookmarks') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BookmarksScreen()),
                  );
                } else if (value == 'share') {
                  if (_user != null) {
                    SharePlus.instance.share(ShareParams(
                        text:
                            'Mira el perfil de @${_user!.username} en Kirux!'));
                  }
                } else if (value == 'admin') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminScreen()),
                  );
                } else if (value == 'suggestions') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const SuggestionsScreen()),
                  );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'switch_account',
                  child: Row(children: [
                    Icon(Icons.swap_horiz_rounded,
                        size: 20, color: colors.primary),
                    const SizedBox(width: 12),
                    Text('Cambiar de cuenta',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: colors.text))
                  ]),
                ),
                PopupMenuItem(
                  value: 'settings',
                  child: Row(children: [
                    Icon(Icons.settings_rounded,
                        size: 20, color: colors.primary),
                    const SizedBox(width: 12),
                    Text('Configuración',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: colors.text))
                  ]),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: Row(children: [
                    Icon(Icons.edit_rounded, size: 20, color: colors.text),
                    const SizedBox(width: 12),
                    Text('Editar perfil', style: TextStyle(color: colors.text))
                  ]),
                ),
                PopupMenuItem(
                  value: 'suggestions',
                  child: Row(children: [
                    Icon(Icons.lightbulb_outline_rounded,
                        size: 20, color: colors.primary),
                    const SizedBox(width: 12),
                    Text('Sugerencias', style: TextStyle(color: colors.text))
                  ]),
                ),
                PopupMenuItem(
                  value: 'bookmarks',
                  child: Row(children: [
                    Icon(Icons.bookmark_border_rounded,
                        size: 20, color: colors.text),
                    const SizedBox(width: 12),
                    Text('Guardados', style: TextStyle(color: colors.text))
                  ]),
                ),
                PopupMenuItem(
                  value: 'share',
                  child: Row(children: [
                    Icon(Icons.share_rounded, size: 20, color: colors.text),
                    const SizedBox(width: 12),
                    Text('Compartir perfil',
                        style: TextStyle(color: colors.text))
                  ]),
                ),
                if (isAdmin)
                  PopupMenuItem(
                    value: 'admin',
                    child: Row(children: [
                      Icon(Icons.admin_panel_settings_rounded,
                          size: 20, color: colors.primary),
                      const SizedBox(width: 12),
                      Text('Panel Admin',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: colors.text))
                    ]),
                  ),
              ],
            )
          else
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: colors.text),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              color: colors.cardElevated,
              onSelected: (value) {
                if (value == 'share') {
                  if (_user != null) {
                    SharePlus.instance.share(ShareParams(
                        text:
                            'Mira el perfil de @${_user!.username} en Kirux!'));
                  }
                } else if (value == 'block') {
                  _toggleBlockUser();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'share',
                    child: Row(children: [
                      Icon(Icons.share_rounded, size: 20, color: colors.text),
                      const SizedBox(width: 12),
                      Text('Compartir perfil',
                          style: TextStyle(color: colors.text))
                    ])),
                PopupMenuItem(
                    value: 'block',
                    child: Row(children: [
                      Icon(
                          _isBlocked
                              ? Icons.lock_open_rounded
                              : Icons.block_rounded,
                          size: 20,
                          color: _isBlocked
                              ? Colors.greenAccent
                              : Colors.redAccent),
                      const SizedBox(width: 12),
                      Text(
                          _isBlocked
                              ? 'Desbloquear usuario'
                              : 'Bloquear usuario',
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _isBlocked
                                  ? Colors.greenAccent
                                  : Colors.redAccent))
                    ])),
              ],
            ),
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
                        Icon(Icons.person_off_rounded,
                            size: 56, color: subtextColor),
                        const SizedBox(height: 16),
                        Text('No se pudo cargar el perfil',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor)),
                        const SizedBox(height: 8),
                        Text(
                            'Verifica tu conexi\\u00f3n a internet o intenta nuevamente',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(fontSize: 13, color: subtextColor)),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Reintentar'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)))),
                      ],
                    ),
                  ),
                )
              : SeasonalParticlesOverlay(
                  child: RefreshIndicator(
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
                                        isLocked: true)),
                                const SliverToBoxAdapter(
                                    child: SizedBox(height: 24)),
                              ])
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
                                        isLocked: false)),
                                SliverToBoxAdapter(
                                  key: _profilePostsSectionKey,
                                  child: SizedBox(
                                    height: 60,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 8, 16, 8),
                                      child: Row(
                                        children: [
                                          _profileFilterChip(
                                              'todos',
                                              'Publicaciones',
                                              Icons.grid_on_rounded,
                                              colors),
                                          const SizedBox(width: 8),
                                          _profileFilterChip(
                                              'virales',
                                              'Populares',
                                              Icons.trending_up_rounded,
                                              colors),
                                          const SizedBox(width: 8),
                                          _profileFilterChip(
                                              'multimedia',
                                              'Multimedia',
                                              Icons.photo_library_outlined,
                                              colors),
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
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (_postsLoading && _posts.isEmpty)
                                  SliverToBoxAdapter(
                                    child: _buildProfilePostsSkeleton(colors),
                                  )
                                else if (_postsLoadError != null &&
                                    _posts.isEmpty)
                                  SliverToBoxAdapter(
                                    child: _buildProfilePostsError(colors),
                                  )
                                else if (displayedPosts.isEmpty)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          24, 26, 24, 42),
                                      child: Column(
                                        children: [
                                          Icon(
                                              _profileFilter == 'multimedia'
                                                  ? Icons.photo_library_outlined
                                                  : Icons.forum_outlined,
                                              size: 42,
                                              color: subtextColor),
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
                                                fontWeight: FontWeight.w700),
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
                                                fontSize: 13),
                                            textAlign: TextAlign.center,
                                          ),
                                          if (_postsHasMore)
                                            TextButton(
                                              onPressed: _postsLoading
                                                  ? null
                                                  : () => _loadPosts(
                                                      loadMore: true),
                                              child: Text(_postsLoading
                                                  ? 'Cargando…'
                                                  : 'Cargar más publicaciones'),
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
                                                  child: Text(_postsLoadError ==
                                                          null
                                                      ? 'Cargar más publicaciones'
                                                      : 'Reintentar carga'),
                                                ),
                                        ),
                                      );
                                    }
                                    final post = displayedPosts[index];
                                    return PostCard(
                                      key: ValueKey(post.id),
                                      post: post,
                                      currentUser: activeUser,
                                      onLikeToggled: () =>
                                          _toggleProfilePostLike(post),
                                      onDeleted: _load,
                                    );
                                  },
                                          childCount: displayedPosts.length +
                                              (_postsHasMore ? 1 : 0))),
                                const SliverToBoxAdapter(
                                    child: SizedBox(height: 24)),
                              ]),
                  ),
                ),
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              color.withValues(alpha: 0.19),
              color.withValues(alpha: 0.07),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.42)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 13, color: color),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.55,
                ),
              ),
            ],
          ),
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
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(height: 4),
        Text(
          '$count',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 17,
            color: colors.text,
          ),
        ),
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
            icon: Icon(Icons.refresh_rounded, color: colors.primary),
          ),
        ],
      ),
      body: FutureBuilder<List<UserModel>>(
        future: _usersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
                child: CircularProgressIndicator(color: colors.primary));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_rounded,
                        size: 40, color: colors.subtext),
                    const SizedBox(height: 12),
                    Text(
                      'No se pudo cargar la lista.',
                      style: TextStyle(
                          color: colors.text, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded),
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
                    child: Icon(Icons.people_outline_rounded,
                        size: 42, color: colors.subtext),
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
                  height: 1, color: colors.border.withValues(alpha: 0.6)),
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
                        ? Icon(Icons.person, color: colors.subtext)
                        : null,
                  ),
                  title: Text(user.fullName,
                      style: TextStyle(
                          color: colors.text, fontWeight: FontWeight.w700)),
                  subtitle: Text('@${user.username}',
                      style: TextStyle(color: colors.subtext)),
                  trailing:
                      Icon(Icons.chevron_right_rounded, color: colors.subtext),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: user.id)),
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
