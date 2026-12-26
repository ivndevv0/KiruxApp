import 'package:flutter/material.dart';
import '../../services/system/visible_refresh.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart' show PostCard;

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});
  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen>
    with VisibleRefresh<BookmarksScreen> {
  List<dynamic> _allPosts = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _requestInFlight = false;
  bool _hasMore = true;
  String? _before;
  String? _beforeId;
  int _offset = 0;
  String _searchQuery = '';
  String _selectedFilter = 'all';
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  Future<void> refreshVisibleContent() async {
    if (!_isLoading &&
        (!_scrollController.hasClients ||
            _scrollController.position.pixels < 80)) {
      await _load(silent: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 700) {
      _load(loadMore: true);
    }
  }

  Future<void> _load({bool loadMore = false, bool silent = false}) async {
    if (_requestInFlight || (loadMore && !_hasMore)) return;
    _requestInFlight = true;
    if (loadMore) {
      setState(() => _isLoadingMore = true);
    } else {
      setState(() {
        _isLoading = !silent;
        _before = null;
        _beforeId = null;
        _offset = 0;
        _hasMore = true;
      });
    }
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final userId = auth.currentUserId;
      if (userId == null) return;
      final page = await ApiService.getBookmarks(
        userId,
        limit: 30,
        offset: _offset,
        before: loadMore ? _before : null,
        beforeId: loadMore ? _beforeId : null,
      );
      if (mounted) {
        setState(() {
          if (loadMore) {
            final knownIds = _allPosts.map((post) => post.id).toSet();
            _allPosts.addAll(page.posts.where((post) => knownIds.add(post.id)));
          } else {
            _allPosts = page.posts;
          }
          _before = page.before;
          _beforeId = page.beforeId;
          _offset = page.nextOffset ?? _offset;
          _hasMore = page.hasMore && page.posts.isNotEmpty;
        });
      }
    } catch (e) {
      debugPrint('Bookmarks error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
      _requestInFlight = false;
    }
  }

  List<dynamic> get _filteredPosts {
    return _allPosts.where((p) {
      final content = (p.content as String? ?? '').toLowerCase();
      final username = (p.username as String? ?? '').toLowerCase();
      final q = _searchQuery.toLowerCase().trim();

      if (q.isNotEmpty && !content.contains(q) && !username.contains(q)) {
        return false;
      }

      if (_selectedFilter == 'media') {
        return p.imageUrls.isNotEmpty ||
            (p.imageUrl?.isNotEmpty ?? false) ||
            (p.videoUrl?.isNotEmpty ?? false);
      } else if (_selectedFilter == 'text') {
        return p.imageUrls.isEmpty &&
            (p.imageUrl?.isEmpty ?? true) &&
            (p.videoUrl?.isEmpty ?? true);
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final displayedPosts = _filteredPosts;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: colors.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Guardados',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: colors.text),
            ),
            if (!_isLoading && _allPosts.isNotEmpty)
              Text(
                '${_allPosts.length} publicaciones guardadas',
                style: TextStyle(
                    color: colors.subtext,
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (!_isLoading && _allPosts.isNotEmpty) ...[
            Container(
              color: colors.surface,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.inputBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: colors.border.withValues(alpha: 0.6)),
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: TextStyle(color: colors.text, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Buscar en guardados...',
                        hintStyle:
                            TextStyle(color: colors.subtext, fontSize: 13),
                        prefixIcon: AdaptiveIcon(Icons.search_rounded,
                            color: colors.subtext, size: 18),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: AdaptiveIcon(Icons.close_rounded,
                                    color: colors.subtext, size: 16),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _FilterChip(
                        label: 'Todos',
                        isSelected: _selectedFilter == 'all',
                        count: _allPosts.length,
                        onTap: () => setState(() => _selectedFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Con Fotos',
                        isSelected: _selectedFilter == 'media',
                        onTap: () => setState(() => _selectedFilter = 'media'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Solo Texto',
                        isSelected: _selectedFilter == 'text',
                        onTap: () => setState(() => _selectedFilter = 'text'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: colors.primary))
                : displayedPosts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: colors.cardElevated,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: colors.border),
                                ),
                                child: AdaptiveIcon(
                                  _searchQuery.isNotEmpty
                                      ? Icons.search_off_rounded
                                      : Icons.bookmark_border_rounded,
                                  size: 38,
                                  color: colors.subtext.withValues(alpha: 0.6),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'No se encontraron resultados'
                                    : 'Sin publicaciones guardadas',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: colors.text),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'Prueba con otras palabras clave'
                                    : 'Guarda posts tocando el icono del marcapáginas para verlos aquí',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: colors.subtext,
                                    fontSize: 13,
                                    height: 1.3),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: colors.primary,
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: displayedPosts.length + (_hasMore ? 1 : 0),
                          itemBuilder: (context, i) {
                            if (i == displayedPosts.length) {
                              return Padding(
                                padding: const EdgeInsets.all(18),
                                child: Center(
                                  child: _isLoadingMore
                                      ? const CircularProgressIndicator()
                                      : TextButton(
                                          onPressed: () =>
                                              _load(loadMore: true),
                                          child: const Text(
                                              'Cargar más guardados'),
                                        ),
                                ),
                              );
                            }
                            final post = displayedPosts[i] as dynamic;
                            return PostCard(
                              post: post,
                              currentUser: null,
                              onLikeToggled: () async {
                                await ApiService.toggleLike(post.id);
                                _load();
                              },
                              onDeleted: _load,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final int? count;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? colors.primary : colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? colors.primary
                : colors.border.withValues(alpha: 0.7),
          ),
          boxShadow: isSelected ? colors.glowShadow : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? (colors.isDark &&
                            colors.themeKey != 'midnight' &&
                            colors.themeKey != 'sunset'
                        ? Colors.black
                        : Colors.white)
                    : colors.subtext,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 12,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.black.withValues(alpha: 0.2)
                      : colors.inputBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: isSelected ? Colors.white : colors.subtext,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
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
