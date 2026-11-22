import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../models/user/user_model.dart';
import '../../models/post/post_model.dart';
import '../../models/community/community_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../profile/profile_screen.dart';
import '../home/home_screen.dart';
import '../community/communities_screen.dart';
import '../community/community_detail_screen.dart';
import '../../widgets/common/user_avatar.dart';
import 'package:cached_network_image/cached_network_image.dart';

class SearchScreen extends StatefulWidget {
  final String? initialQuery;
  final int initialTab;

  const SearchScreen({
    super.key,
    this.initialQuery,
    this.initialTab = 0,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  late TabController _tabController;

  List<UserModel> _userResults = [];
  List<PostModel> _postResults = [];
  List<Map<String, dynamic>> _hashtagResults = [];
  List<CommunityModel> _communityResults = [];

  List<UserModel> _suggested = [];
  List<Map<String, dynamic>> _trendingHashtags = [];
  List<String> _recentSearches = [];
  List<PostModel> _exploreMediaPosts = [];
  List<CommunityModel> _suggestedCommunities = [];
  UserModel? _currentUser;

  bool _isLoading = false;
  bool _loadingSuggested = true;
  Timer? _debounce;
  int _searchRequestId = 0;

  static const String _recentKey = 'kirux_recent_searches_v2';
  static const String _mushhxId = 'e43f9dc1-b2f1-49f8-8da0-31c73fe09c99';

  Future<String> _recentKeyForCurrentUser() async {
    final userId = await AuthService.getCurrentUserId();
    return '$_recentKey:${userId?.isNotEmpty == true ? userId : 'guest'}';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 4),
    );

    _loadRecentSearches();
    _loadCurrentUser();

    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _controller.text = widget.initialQuery!;
      if (widget.initialQuery!.startsWith('#') && widget.initialTab == 0) {
        _tabController.index = 4;
      }
      _onSearch(widget.initialQuery!);
    }
    _loadDiscoverData();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid == null || uid.isEmpty) return;
      final u = await ApiService.getProfile(uid);
      if (mounted) setState(() => _currentUser = u);
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchRequestId++;
    _controller.dispose();
    _tabController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(await _recentKeyForCurrentUser()) ?? [];
      if (mounted) {
        setState(() => _recentSearches = list);
      }
    } catch (_) {}
  }

  Future<void> _saveRecentSearch(String query) async {
    final q = query.trim();
    if (q.length < 2) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _recentKeyForCurrentUser();
      final list =
          List<String>.from(prefs.getStringList(key) ?? const <String>[]);
      list.remove(q);
      list.insert(0, q);
      if (list.length > 10) list.removeLast();
      await prefs.setStringList(key, list);
      if (mounted) setState(() => _recentSearches = list);
    } catch (_) {}
  }

  Future<void> _removeRecentSearch(String q) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _recentKeyForCurrentUser();
      final list =
          List<String>.from(prefs.getStringList(key) ?? const <String>[])
            ..remove(q);
      await prefs.setStringList(key, list);
      if (mounted) setState(() => _recentSearches = list);
    } catch (_) {}
  }

  Future<void> _clearRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(await _recentKeyForCurrentUser());
      if (mounted) setState(() => _recentSearches = []);
    } catch (_) {}
  }

  Future<void> _loadDiscoverData() async {
    setState(() => _loadingSuggested = true);
    try {
      final uid = await AuthService.getCurrentUserId();
      final usersFuture = ApiService.getSuggestedUsers();
      final trendingFuture = ApiService.getTrendingHashtags();
      final results = await Future.wait([usersFuture, trendingFuture]);

      final users = results[0] as List<UserModel>;
      final trending = results[1] as List<Map<String, dynamic>>;

      final filtered = users.where((u) => u.id != uid).toList();
      final mushhxIdx = filtered.indexWhere(
          (u) => u.id == _mushhxId || u.username.toLowerCase() == 'mushhx');
      UserModel? mushhxUser;
      if (mushhxIdx >= 0) {
        mushhxUser = filtered.removeAt(mushhxIdx);
      }
      filtered.shuffle();
      if (mushhxUser != null) {
        filtered.insert(0, mushhxUser);
      }

      if (mounted) {
        setState(() {
          _suggested = filtered;
          _trendingHashtags = trending;
        });
      }
      try {
        final explore = await ApiService.getCachedFeed(
            mode: 'publico', filter: 'populares');
        if (mounted && explore.isNotEmpty) {
          setState(() => _exploreMediaPosts = explore);
        } else {
          final live = await ApiService.getFeed(uid ?? '',
              mode: 'publico', filter: 'populares');
          if (mounted && live.isNotEmpty)
            setState(() => _exploreMediaPosts = live);
        }
      } catch (_) {}
      try {
        final comms = await ApiService.getCommunities();
        if (mounted) setState(() => _suggestedCommunities = comms);
      } catch (_) {}
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingSuggested = false);
    }
  }

  void _onSearch(String value) {
    final requestId = ++_searchRequestId;
    _debounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _userResults = [];
        _postResults = [];
        _hashtagResults = [];
        _communityResults = [];
        _isLoading = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() => _isLoading = true);
      _saveRecentSearch(query);
      try {
        final searchData = await ApiService.searchGlobal(query);
        final users = (searchData['users'] as List<UserModel>?) ?? [];
        final posts = (searchData['posts'] as List<PostModel>?) ?? [];
        final matchedTags =
            (searchData['hashtags'] as List<Map<String, dynamic>>?) ?? [];
        final comms =
            (searchData['communities'] as List<CommunityModel>?) ?? [];

        final mushhxIndex = users.indexWhere((u) => u.id == _mushhxId);
        if (mushhxIndex > 0) {
          final mushhx = users.removeAt(mushhxIndex);
          users.insert(0, mushhx);
        }

        if (mounted &&
            requestId == _searchRequestId &&
            _controller.text.trim() == query) {
          setState(() {
            _userResults = users;
            _postResults = posts;
            _hashtagResults = matchedTags;
            _communityResults = comms;
          });
        }
      } catch (_) {
        if (mounted &&
            requestId == _searchRequestId &&
            _controller.text.trim() == query) {
          setState(() {
            _userResults = [];
            _postResults = [];
            _hashtagResults = [];
            _communityResults = [];
          });
        }
      } finally {
        if (mounted && requestId == _searchRequestId) {
          setState(() => _isLoading = false);
        }
      }
    });
  }

  void _selectHashtag(String tag) {
    final clean = tag.replaceFirst(RegExp(r'^#'), '');
    final formattedTag = '#$clean';
    _controller.text = formattedTag;
    _tabController.animateTo(4);
    _onSearch(formattedTag);
  }

  void _selectRecent(String text) {
    _controller.text = text;
    _onSearch(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bg = colors.bg;
    final appBarBg = colors.surface;
    final inputBg = colors.inputBg;
    final showResults = _controller.text.trim().length >= 2;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        elevation: 0,
        titleSpacing: 12,
        title: Container(
          height: 44,
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: _controller,
            onChanged: (v) {
              setState(() {});
              _onSearch(v);
            },
            style: TextStyle(
                fontSize: 14.5,
                color: colors.text,
                fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'Buscar personas, comunidades, posts...',
              hintStyle: TextStyle(
                color: colors.subtext.withValues(alpha: 0.65),
                fontSize: 13.5,
              ),
              prefixIcon:
                  Icon(Icons.search_rounded, color: colors.primary, size: 20),
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear_rounded,
                          color: colors.subtext, size: 18),
                      onPressed: () {
                        _controller.clear();
                        setState(() {
                          _userResults = [];
                          _postResults = [];
                          _hashtagResults = [];
                        });
                      })
                  : null,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(showResults ? 52.0 : 0.0),
          child: showResults
              ? Column(
                  children: [
                    if (_isLoading)
                      LinearProgressIndicator(
                        minHeight: 2,
                        color: colors.primary,
                        backgroundColor: colors.primary.withValues(alpha: 0.2),
                      ),
                    Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: colors.cardElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: colors.border.withValues(alpha: 0.5)),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        indicator: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        dividerColor: Colors.transparent,
                        labelColor: Colors.white,
                        unselectedLabelColor: colors.subtext,
                        labelStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800),
                        unselectedLabelStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                        tabs: [
                          const Tab(text: 'Todo'),
                          Tab(
                            text: _userResults.isEmpty
                                ? 'Personas'
                                : 'Personas (${_userResults.length})',
                          ),
                          Tab(
                            text: _communityResults.isEmpty
                                ? 'Comunidades'
                                : 'Comunidades (${_communityResults.length})',
                          ),
                          Tab(
                            text: _postResults.isEmpty
                                ? 'Publicaciones'
                                : 'Publicaciones (${_postResults.length})',
                          ),
                          Tab(
                            text: _hashtagResults.isEmpty
                                ? '#Hashtags'
                                : '#Hashtags (${_hashtagResults.length})',
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ),
      body: showResults
          ? TabBarView(
              controller: _tabController,
              children: [
                _buildAllTab(colors),
                _buildUsersTab(colors),
                _buildCommunitiesTab(colors),
                _buildPostsTab(colors),
                _buildHashtagsTab(colors),
              ],
            )
          : _buildDiscover(colors),
    );
  }

  Widget _buildAllTab(AppColors colors) {
    if (_userResults.isEmpty &&
        _communityResults.isEmpty &&
        _postResults.isEmpty &&
        _hashtagResults.isEmpty) {
      if (_isLoading) {
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: const [
            PostSkeletonCard(),
            PostSkeletonCard(),
            PostSkeletonCard(),
          ],
        );
      }
      return _buildEmptyState(
          colors, 'Sin resultados para "${_controller.text}"');
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        if (_userResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Personas',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.text,
                  ),
                ),
                TextButton(
                  onPressed: () => _tabController.animateTo(1),
                  child: Text(
                    'Ver todos (${_userResults.length})',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ..._userResults
              .take(3)
              .map((u) => _UserTile(user: u, showFollowButton: true)),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.divider),
        ],
        if (_communityResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Comunidades',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.text,
                  ),
                ),
                TextButton(
                  onPressed: () => _tabController.animateTo(2),
                  child: Text(
                    'Ver todas (${_communityResults.length})',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ..._communityResults
              .take(3)
              .map((c) => _buildCommunityTile(colors, c)),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.divider),
        ],
        if (_hashtagResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Hashtags relacionados',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colors.text,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: _hashtagResults.take(8).map((t) {
                final tag = t['hashtag']?.toString() ?? '';
                final count = t['count'] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Icon(Icons.tag_rounded,
                        size: 16, color: colors.primary),
                    label: Text('#$tag ($count)'),
                    backgroundColor: colors.card,
                    side:
                        BorderSide(color: colors.border.withValues(alpha: 0.6)),
                    labelStyle: TextStyle(
                      color: colors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    onPressed: () => _selectHashtag(tag),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.divider),
        ],
        if (_postResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Publicaciones (${_postResults.length})',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colors.text,
              ),
            ),
          ),
          ..._postResults.map(
            (p) => PostCard(
              post: p,
              currentUser: _currentUser,
              onLikeToggled: () async {
                final idx = _postResults.indexWhere((item) => item.id == p.id);
                if (idx >= 0) {
                  final cur = _postResults[idx];
                  final newLiked = !cur.userHasLiked;
                  setState(() {
                    _postResults[idx] = cur.copyWith(
                      likeCount: newLiked
                          ? cur.likeCount + 1
                          : (cur.likeCount > 0 ? cur.likeCount - 1 : 0),
                      userHasLiked: newLiked,
                    );
                  });
                }
                await ApiService.toggleLike(p.id);
              },
              onDeleted: () => _onSearch(_controller.text),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildUsersTab(AppColors colors) {
    if (_userResults.isEmpty) {
      if (_isLoading) {
        return Center(child: CircularProgressIndicator(color: colors.primary));
      }
      return _buildEmptyState(
          colors, 'No se encontraron personas con ese nombre');
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _userResults.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        indent: 72,
        endIndent: 16,
        color: colors.divider,
      ),
      itemBuilder: (_, i) =>
          _UserTile(user: _userResults[i], showFollowButton: true),
    );
  }

  Widget _buildPostsTab(AppColors colors) {
    if (_postResults.isEmpty) {
      if (_isLoading) {
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: const [
            PostSkeletonCard(),
            PostSkeletonCard(),
            PostSkeletonCard(),
          ],
        );
      }
      return _buildEmptyState(
          colors, 'No se encontraron publicaciones con ese contenido');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _postResults.length,
      itemBuilder: (_, i) {
        final p = _postResults[i];
        return PostCard(
          post: p,
          currentUser: _currentUser,
          onLikeToggled: () async {
            final idx = _postResults.indexWhere((item) => item.id == p.id);
            if (idx >= 0) {
              final cur = _postResults[idx];
              final newLiked = !cur.userHasLiked;
              setState(() {
                _postResults[idx] = cur.copyWith(
                  likeCount: newLiked
                      ? cur.likeCount + 1
                      : (cur.likeCount > 0 ? cur.likeCount - 1 : 0),
                  userHasLiked: newLiked,
                );
              });
            }
            await ApiService.toggleLike(p.id);
          },
          onDeleted: () => _onSearch(_controller.text),
        );
      },
    );
  }

  Widget _buildHashtagsTab(AppColors colors) {
    if (_hashtagResults.isEmpty) {
      if (_isLoading) {
        return Center(child: CircularProgressIndicator(color: colors.primary));
      }
      return _buildEmptyState(
          colors, 'No se encontraron hashtags que coincidan');
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _hashtagResults.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        indent: 64,
        endIndent: 16,
        color: colors.divider,
      ),
      itemBuilder: (_, i) {
        final t = _hashtagResults[i];
        final tag = t['hashtag']?.toString() ?? '';
        final count = t['count'] ?? 0;
        return ListTile(
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.tag_rounded, color: colors.primary, size: 22),
          ),
          title: Text(
            '#$tag',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: colors.text,
            ),
          ),
          subtitle: Text(
            '$count ${count == 1 ? 'publicación' : 'publicaciones'}',
            style: TextStyle(color: colors.subtext, fontSize: 13),
          ),
          trailing: Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: colors.subtext.withValues(alpha: 0.6)),
          onTap: () => _selectHashtag(tag),
        );
      },
    );
  }

  Widget _buildCommunitiesTab(AppColors colors) {
    if (_communityResults.isEmpty) {
      if (_isLoading) {
        return Center(child: CircularProgressIndicator(color: colors.primary));
      }
      return _buildEmptyState(
          colors, 'No se encontraron comunidades que coincidan');
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _communityResults.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        indent: 72,
        color: colors.divider,
      ),
      itemBuilder: (_, i) => _buildCommunityTile(colors, _communityResults[i]),
    );
  }

  Widget _buildCommunityTile(AppColors colors, CommunityModel c) {
    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border.withValues(alpha: 0.5)),
        ),
        child: c.iconUrl.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: c.iconUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      Icon(Icons.groups_rounded, color: colors.primary),
                ),
              )
            : Center(
                child: Text(
                  c.displayName.isNotEmpty
                      ? c.displayName[0].toUpperCase()
                      : 'C',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: colors.primary,
                    fontSize: 18,
                  ),
                ),
              ),
      ),
      title: Text(
        c.displayName,
        style: TextStyle(
            fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
      ),
      subtitle: Text(
        'c/${c.name} • ${c.membersCount} ${c.membersCount == 1 ? 'miembro' : 'miembros'}',
        style: TextStyle(color: colors.subtext, fontSize: 12),
      ),
      trailing: ElevatedButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => CommunityDetailScreen(community: c)),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: c.isMember ? colors.cardElevated : colors.primary,
          foregroundColor: c.isMember ? colors.text : Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: Text(
          c.isMember ? 'Unido' : 'Ver',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CommunityDetailScreen(community: c)),
      ),
    );
  }

  Widget _buildEmptyState(AppColors colors, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.cardElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.search_off_rounded,
                  size: 52, color: colors.subtext.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                color: colors.subtext,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscover(AppColors colors) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Búsquedas recientes
          if (_recentSearches.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.history_rounded,
                          size: 18, color: colors.subtext),
                      const SizedBox(width: 8),
                      Text(
                        'Búsquedas recientes',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: _clearRecentSearches,
                    child: Text(
                      'Borrar todo',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: _recentSearches.map((term) {
                  return Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      avatar: Icon(Icons.search_rounded,
                          size: 14, color: colors.subtext),
                      label: Text(term),
                      labelStyle: TextStyle(
                          color: colors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                      backgroundColor: colors.cardElevated,
                      side: BorderSide(
                          color: colors.border.withValues(alpha: 0.5)),
                      deleteIcon: Icon(Icons.close_rounded,
                          size: 14, color: colors.subtext),
                      onDeleted: () => _removeRecentSearch(term),
                      onPressed: () => _selectRecent(term),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 2. Hashtags populares
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Builder(
              builder: (_) {
                final lang = (_currentUser?.language ?? 'es').toLowerCase();
                final headerText = lang == 'en'
                    ? 'Related Hashtags'
                    : (lang == 'fr'
                        ? 'Hashtags populaires'
                        : (lang == 'pt'
                            ? 'Hashtags populares'
                            : 'Hashtags populares'));
                return Row(
                  children: [
                    Icon(Icons.tag_rounded, size: 16, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      headerText,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: Builder(
              builder: (context) {
                final dynamicTags = _trendingHashtags.isNotEmpty
                    ? _trendingHashtags
                    : [
                        {'hashtag': 'kirux', 'count': 45},
                        {'hashtag': 'gaming', 'count': 32},
                        {'hashtag': 'tecnologia', 'count': 26},
                        {'hashtag': 'musica', 'count': 21},
                        {'hashtag': 'arte', 'count': 18},
                        {'hashtag': 'comunidad', 'count': 14},
                      ];

                return ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  physics: const BouncingScrollPhysics(),
                  itemCount: dynamicTags.length,
                  itemBuilder: (_, idx) {
                    final item = dynamicTags[idx];
                    final rawTag =
                        (item['hashtag'] ?? item['tag'] ?? item['name'] ?? '')
                            .toString()
                            .replaceFirst(RegExp(r'^#'), '');
                    final count = item['count'] is int
                        ? item['count'] as int
                        : int.tryParse(item['count']?.toString() ?? '0');
                    return _buildHashtagPill(rawTag,
                        count: count, colors: colors);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // 3. Media Explore Grid (3-column photo grid matching screenshot)
          _buildExploreMediaGrid(colors),

          const SizedBox(height: 16),

          // 4. Comunidades Destacadas
          if (_suggestedCommunities.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.groups_rounded,
                          size: 18, color: colors.primary),
                      const SizedBox(width: 6),
                      Text(
                        'Comunidades Destacadas',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CommunitiesScreen()),
                      );
                    },
                    child: Text(
                      'Ver todas',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 110,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _suggestedCommunities.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final comm = _suggestedCommunities[i];
                  return GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              CommunityDetailScreen(community: comm)),
                    ),
                    child: Container(
                      width: 150,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: colors.border.withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: comm.iconUrl.isNotEmpty
                                    ? ClipOval(
                                        child: CachedNetworkImage(
                                          imageUrl: comm.iconUrl,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) => Icon(
                                              Icons.groups_rounded,
                                              size: 18,
                                              color: colors.primary),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          comm.displayName.isNotEmpty
                                              ? comm.displayName[0]
                                                  .toUpperCase()
                                              : 'C',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: colors.primary,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  comm.category,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            comm.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: colors.text,
                            ),
                          ),
                          Text(
                            '${comm.membersCount} miembros',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.subtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Icon(Icons.person_add_outlined,
                    size: 20, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  'Cuentas sugeridas',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: colors.text,
                  ),
                ),
              ],
            ),
          ),
          if (_loadingSuggested)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: CircularProgressIndicator(color: colors.primary),
              ),
            )
          else if (_suggested.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Vuelve en unos días para ver sugerencias',
                  style: TextStyle(color: colors.subtext, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            Container(
              color: colors.card,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _suggested.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  indent: 72,
                  endIndent: 16,
                  color: colors.divider,
                ),
                itemBuilder: (_, i) => _UserTile(
                  user: _suggested[i],
                  showFollowButton: true,
                ),
              ),
            ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildHashtagPill(String tag,
      {int? count, String? avatarUrl, required AppColors colors}) {
    return GestureDetector(
      onTap: () => _selectHashtag(tag),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (avatarUrl != null && avatarUrl.isNotEmpty) ...[
              CircleAvatar(
                radius: 10,
                backgroundImage: NetworkImage(avatarUrl),
                onBackgroundImageError: (_, __) {},
                backgroundColor: colors.inputBg,
              ),
              const SizedBox(width: 6),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.tag_rounded, size: 12, color: colors.primary),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              '#$tag',
              style: TextStyle(
                color: colors.text,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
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
      ),
    );
  }

  Widget _buildExploreMediaGrid(AppColors colors) {
    final mediaList = <Map<String, dynamic>>[];

    for (final post in _exploreMediaPosts) {
      if (post.imageUrl != null && post.imageUrl!.isNotEmpty) {
        mediaList.add({'url': post.imageUrl!, 'post': post});
      }
      for (final u in post.imageUrls) {
        if (u.isNotEmpty && !mediaList.any((m) => m['url'] == u)) {
          mediaList.add({'url': u, 'post': post});
        }
      }
    }

    // Default sample curated media matching user's explore screenshot if few posts are uploaded
    final defaultMedia = [
      {
        'url':
            'https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=400&q=80',
        'tag': 'animals'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1583511655857-d19b40a7a54e?w=400&q=80',
        'tag': 'dogsofinstagram'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=400&q=80',
        'tag': 'thedailykitten'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=400&q=80',
        'tag': 'photography'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1513694203232-719a280e022f?w=400&q=80',
        'tag': 'architecture'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1537151625747-768eb6cf92b2?w=400&q=80',
        'tag': 'pets'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1513519245088-0e12902e5a38?w=400&q=80',
        'tag': 'decor'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=400&q=80',
        'tag': 'art'
      },
      {
        'url':
            'https://images.unsplash.com/photo-1538481199705-c710c4e965fc?w=400&q=80',
        'tag': 'gaming'
      },
    ];

    final displayList = mediaList.isNotEmpty ? mediaList : defaultMedia;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: displayList.length.clamp(0, 18),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
          childAspectRatio: 1.0,
        ),
        itemBuilder: (context, index) {
          final item = displayList[index];
          final url = item['url'] as String;
          final post = item['post'] as PostModel?;
          final tag = item['tag'] as String?;

          return GestureDetector(
            onTap: () {
              if (post != null) {
                showDialog(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding: const EdgeInsets.all(12),
                    child: SingleChildScrollView(
                      child: PostCard(
                        post: post,
                        currentUser: _currentUser,
                        onLikeToggled: () {},
                      ),
                    ),
                  ),
                );
              } else if (tag != null) {
                _selectHashtag(tag);
              }
            },
            child: Container(
              color: colors.inputBg,
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: colors.inputBg,
                  child: Icon(Icons.image_outlined,
                      color: colors.subtext, size: 24),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _UserTile extends StatefulWidget {
  final UserModel user;
  final bool showFollowButton;
  const _UserTile({required this.user, this.showFollowButton = false});
  @override
  State<_UserTile> createState() => _UserTileState();
}

class _UserTileState extends State<_UserTile> {
  bool _isFollowing = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _isFollowing = widget.user.isFollowing;
  }

  @override
  void didUpdateWidget(covariant _UserTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        oldWidget.user.isFollowing != widget.user.isFollowing) {
      _isFollowing = widget.user.isFollowing;
    }
  }

  Future<void> _toggleFollow() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await ApiService.toggleFollow(widget.user.id);
      if (mounted) setState(() => _isFollowing = !_isFollowing);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudo actualizar el seguimiento: $error'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textColor = colors.text;
    final subColor = colors.subtext;
    final role = widget.user.staffRole;

    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProfileScreen(userId: widget.user.id),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            UserAvatar(
              radius: 24,
              imageUrl: widget.user.avatarUrl,
              username: widget.user.username,
              backgroundColor: role != StaffRole.none
                  ? role.color.withValues(alpha: 0.2)
                  : colors.primary.withValues(alpha: 0.15),
              iconColor: role != StaffRole.none ? role.color : colors.primary,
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
                          widget.user.fullName,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: textColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.user.isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.verified,
                            size: 16, color: Color(0xFF007AFF)),
                      ],
                      if (role != StaffRole.none) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: role.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            role.label,
                            style: TextStyle(
                              color: role.color,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${widget.user.username}',
                    style: TextStyle(
                      fontSize: 13,
                      color: subColor,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.showFollowButton) ...[
              const SizedBox(width: 8),
              SizedBox(
                height: 32,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _toggleFollow,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _isFollowing ? colors.cardElevated : colors.primary,
                    foregroundColor: _isFollowing ? textColor : Colors.white,
                    elevation: 0,
                    side:
                        _isFollowing ? BorderSide(color: colors.border) : null,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isLoading
                      ? SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _isFollowing ? textColor : Colors.white,
                          ),
                        )
                      : Text(
                          _isFollowing ? 'Siguiendo' : 'Seguir',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
